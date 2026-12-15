import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:url_launcher/url_launcher.dart';

enum PremiumBillingIssue {
  storeUnavailable,
  productUnavailable,
  loginRequired,
  purchaseFailed,
  verificationFailed,
  subscriptionInactive,
  restoreFailed,
  manageFailed,
}

class PlayBillingService extends ChangeNotifier {
  static const productId = 'oynmusic_premium';
  static const monthlyBasePlanId = 'monthly';
  static const _packageName = 'com.ahmed.oyn_music';
  static const _defaultWorkerEndpoint =
      'https://oynmusic.ahmedoyan101.workers.dev/verifyPlaySubscription';
  static const _workerEndpoint = String.fromEnvironment(
    'PLAY_BILLING_WORKER_URL',
    defaultValue: _defaultWorkerEndpoint,
  );
  static const _tokenStoragePrefix = 'verified_play_purchase_token_';
  static const _expiryStoragePrefix = 'verified_play_expiry_ms_';

  final InAppPurchase _store = InAppPurchase.instance;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final http.Client _httpClient = http.Client();

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  Future<void> _purchaseUpdateQueue = Future<void>.value();
  final List<PurchaseDetails> _deferredPurchases = <PurchaseDetails>[];
  Timer? _expiryTimer;
  ProductDetails? _monthlyProduct;
  String? _firebaseUserId;
  String? _autoRefreshAttemptedUid;
  DateTime? _premiumExpiresAt;
  PremiumBillingIssue? _issue;
  bool _isStoreAvailable = false;
  bool _isLoading = true;
  bool _isPurchasing = false;
  bool _isRestoring = false;
  bool _hasActiveSubscription = false;
  bool _disposed = false;

  ProductDetails? get monthlyProduct => _monthlyProduct;
  String? get monthlyPrice => _monthlyProduct?.price;
  PremiumBillingIssue? get issue => _issue;
  DateTime? get premiumExpiresAt => _premiumExpiresAt;
  bool get isLoading => _isLoading;
  bool get isPurchasing => _isPurchasing;
  bool get isRestoring => _isRestoring;
  bool get isStoreAvailable => _isStoreAvailable;
  bool get hasActiveSubscription =>
      _hasActiveSubscription &&
      _premiumExpiresAt != null &&
      _premiumExpiresAt!.isAfter(DateTime.now());
  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  PlayBillingService() {
    if (isSupported) {
      _purchaseSubscription = _store.purchaseStream.listen(
        _queuePurchaseUpdates,
        onError: (Object error) {
          debugPrint('Google Play purchase stream failed: $error');
          _setIssue(PremiumBillingIssue.purchaseFailed);
        },
      );
    }
  }

  Future<void> initialize() async {
    if (!isSupported) {
      _isLoading = false;
      _issue = PremiumBillingIssue.storeUnavailable;
      _notifyListeners();
      return;
    }

    await loadProducts();
    await _refreshCurrentUser();
  }

  Future<void> loadProducts() async {
    if (!isSupported) {
      _isLoading = false;
      _issue = PremiumBillingIssue.storeUnavailable;
      _notifyListeners();
      return;
    }

    _isLoading = true;
    _issue = null;
    _notifyListeners();

    try {
      _isStoreAvailable = await _store.isAvailable();
      if (!_isStoreAvailable) {
        _monthlyProduct = null;
        _issue = PremiumBillingIssue.storeUnavailable;
        return;
      }

      final response = await _store.queryProductDetails({productId});
      if (response.error != null) {
        debugPrint(
          'Google Play product query failed: ${response.error!.code} '
          '${response.error!.message}',
        );
        _monthlyProduct = null;
        _issue = PremiumBillingIssue.storeUnavailable;
        return;
      }

      final plans = response.productDetails
          .whereType<GooglePlayProductDetails>()
          .where((product) => product.id == productId);
      for (final plan in plans) {
        final index = plan.subscriptionIndex;
        final offers = plan.productDetails.subscriptionOfferDetails;
        if (index == null || offers == null || index >= offers.length) {
          continue;
        }

        final offer = offers[index];
        if (offer.basePlanId == monthlyBasePlanId && offer.offerId == null) {
          _monthlyProduct = plan;
          break;
        }
      }

      if (_monthlyProduct == null) {
        _issue = PremiumBillingIssue.productUnavailable;
      }
    } catch (error) {
      debugPrint('Google Play products could not be loaded: $error');
      _monthlyProduct = null;
      _issue = PremiumBillingIssue.storeUnavailable;
    } finally {
      _isLoading = false;
      _notifyListeners();
    }
  }

  Future<void> setFirebaseUser(String? userId) async {
    if (_firebaseUserId == userId) return;
    _firebaseUserId = userId;
    _autoRefreshAttemptedUid = null;
    _expiryTimer?.cancel();
    _issue = null;
    _hasActiveSubscription = false;
    _premiumExpiresAt = null;

    if (userId == null || !isSupported) {
      _notifyListeners();
      return;
    }

    await _loadCachedEntitlement(userId);
    if (_deferredPurchases.isNotEmpty) {
      final pending = List<PurchaseDetails>.from(_deferredPurchases);
      _deferredPurchases.clear();
      _queuePurchaseUpdates(pending);
    }
    await _refreshCurrentUser();
  }

  Future<void> _refreshCurrentUser() async {
    final userId = _firebaseUserId;
    if (userId == null ||
        !_isStoreAvailable ||
        _autoRefreshAttemptedUid == userId) {
      return;
    }

    _autoRefreshAttemptedUid = userId;
    try {
      final token = await _secureStorage.read(key: _tokenKey(userId));
      if (token != null && token.isNotEmpty) {
        await _verifyPurchaseToken(token, userId);
      } else {
        await _store.restorePurchases(applicationUserName: userId);
      }
    } catch (error) {
      debugPrint('Premium entitlement refresh failed: $error');
      _issue ??= PremiumBillingIssue.verificationFailed;
      _notifyListeners();
    }
  }

  Future<void> _loadCachedEntitlement(String userId) async {
    final expiryValue = await _secureStorage.read(key: _expiryKey(userId));
    final expiryMillis = int.tryParse(expiryValue ?? '');
    if (expiryMillis == null) return;

    final expiry = DateTime.fromMillisecondsSinceEpoch(expiryMillis);
    if (expiry.isAfter(DateTime.now())) {
      _setActiveEntitlement(expiry);
    } else {
      await _deleteCachedEntitlement(userId);
    }
  }

  Future<void> purchaseMonthly() async {
    if (_firebaseUserId == null) {
      _setIssue(PremiumBillingIssue.loginRequired);
      return;
    }
    if (!_isStoreAvailable) {
      await loadProducts();
    }
    final product = _monthlyProduct;
    if (product == null || product is! GooglePlayProductDetails) {
      _setIssue(PremiumBillingIssue.productUnavailable);
      return;
    }

    final offerToken = product.offerToken;
    if (offerToken == null || offerToken.isEmpty) {
      _setIssue(PremiumBillingIssue.productUnavailable);
      return;
    }

    _issue = null;
    _isPurchasing = true;
    _notifyListeners();

    try {
      final purchaseStarted = await _store.buyNonConsumable(
        purchaseParam: GooglePlayPurchaseParam(
          productDetails: product,
          applicationUserName: _firebaseUserId,
          offerToken: offerToken,
        ),
      );
      if (!purchaseStarted) {
        _isPurchasing = false;
        _issue = PremiumBillingIssue.purchaseFailed;
        _notifyListeners();
      }
    } catch (error) {
      debugPrint('Google Play purchase could not start: $error');
      _isPurchasing = false;
      _issue = PremiumBillingIssue.purchaseFailed;
      _notifyListeners();
    }
  }

  Future<void> restorePurchases() async {
    final userId = _firebaseUserId;
    if (userId == null) {
      _setIssue(PremiumBillingIssue.loginRequired);
      return;
    }
    if (!_isStoreAvailable) {
      _setIssue(PremiumBillingIssue.storeUnavailable);
      return;
    }

    _issue = null;
    _isRestoring = true;
    _notifyListeners();
    try {
      await _store.restorePurchases(applicationUserName: userId);
    } catch (error) {
      debugPrint('Google Play purchase restore failed: $error');
      _issue = PremiumBillingIssue.restoreFailed;
    } finally {
      _isRestoring = false;
      _notifyListeners();
    }
  }

  Future<void> refreshSubscriptionStatus() async {
    final userId = _firebaseUserId;
    if (userId == null || !_isStoreAvailable) return;

    final token = await _secureStorage.read(key: _tokenKey(userId));
    if (token == null || token.isEmpty) return;

    try {
      await _verifyPurchaseToken(token, userId);
    } catch (error) {
      debugPrint('Premium subscription status refresh failed: $error');
      _issue = PremiumBillingIssue.verificationFailed;
      _notifyListeners();
    }
  }

  Future<void> manageSubscription() async {
    final uri = Uri.https(
      'play.google.com',
      '/store/account/subscriptions',
      {'package': _packageName, 'sku': productId},
    );
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _setIssue(PremiumBillingIssue.manageFailed);
      }
    } catch (error) {
      debugPrint('Google Play subscription management could not open: $error');
      _setIssue(PremiumBillingIssue.manageFailed);
    }
  }

  void _queuePurchaseUpdates(List<PurchaseDetails> purchases) {
    _purchaseUpdateQueue = _purchaseUpdateQueue.then((_) async {
      for (final purchase in purchases) {
        await _processPurchase(purchase);
      }
    }).catchError((Object error) {
      debugPrint('Google Play purchase update failed: $error');
      _isPurchasing = false;
      _issue = PremiumBillingIssue.purchaseFailed;
      _notifyListeners();
    });
  }

  Future<void> _processPurchase(PurchaseDetails purchase) async {
    switch (purchase.status) {
      case PurchaseStatus.pending:
        _isPurchasing = true;
        _notifyListeners();
        return;
      case PurchaseStatus.canceled:
        _isPurchasing = false;
        _notifyListeners();
        return;
      case PurchaseStatus.error:
        debugPrint(
          'Google Play purchase error: ${purchase.error?.code} '
          '${purchase.error?.message}',
        );
        _isPurchasing = false;
        _issue = PremiumBillingIssue.purchaseFailed;
        await _completePurchaseIfNeeded(purchase);
        _notifyListeners();
        return;
      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        break;
    }

    if (purchase.productID != productId) {
      debugPrint(
          'Ignoring unrecognized subscription product ${purchase.productID}.');
      _isPurchasing = false;
      await _completePurchaseIfNeeded(purchase);
      _notifyListeners();
      return;
    }

    final userId = _firebaseUserId;
    final purchaseToken =
        purchase.verificationData.serverVerificationData.trim();
    if (userId == null) {
      final alreadyDeferred = _deferredPurchases.any(
        (item) =>
            item.verificationData.serverVerificationData.trim() ==
            purchaseToken,
      );
      if (!alreadyDeferred && purchaseToken.isNotEmpty) {
        _deferredPurchases.add(purchase);
      }
      _isPurchasing = false;
      _issue = PremiumBillingIssue.loginRequired;
      _notifyListeners();
      return;
    }
    if (purchaseToken.isEmpty) {
      _isPurchasing = false;
      _issue = PremiumBillingIssue.verificationFailed;
      _notifyListeners();
      return;
    }

    _isPurchasing = true;
    _issue = null;
    _notifyListeners();
    try {
      final isActive = await _verifyPurchaseToken(purchaseToken, userId);
      if (isActive) {
        await _completePurchaseIfNeeded(purchase);
      }
    } catch (error) {
      debugPrint('Google Play purchase verification failed: $error');
      _issue = PremiumBillingIssue.verificationFailed;
    } finally {
      _isPurchasing = false;
      _notifyListeners();
    }
  }

  Future<bool> _verifyPurchaseToken(String purchaseToken, String userId) async {
    final endpoint = Uri.tryParse(_workerEndpoint);
    if (endpoint == null ||
        endpoint.scheme != 'https' ||
        endpoint.host.isEmpty ||
        endpoint.path != '/verifyPlaySubscription' ||
        endpoint.hasQuery ||
        endpoint.hasFragment) {
      throw StateError('The Play Billing Worker URL is not configured.');
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != userId) {
      throw StateError('The signed-in account changed during verification.');
    }
    final idToken = await user.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Could not obtain a Firebase sign-in token.');
    }

    final response = await _httpClient
        .post(
          endpoint,
          headers: {
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'productId': productId,
            'purchaseToken': purchaseToken,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      debugPrint(
        'Play Billing Worker verification failed: '
        'HTTP ${response.statusCode}',
      );
      throw StateError('Play Billing verification request failed.');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid Play Billing Worker response.');
    }

    if (_firebaseUserId != userId) {
      throw StateError('The signed-in account changed during verification.');
    }

    final data = decoded;
    final expiresAt = DateTime.tryParse(data['expiresAt'] as String? ?? '');
    final isActive = data['active'] == true &&
        expiresAt != null &&
        expiresAt.isAfter(DateTime.now());
    if (!isActive) {
      _hasActiveSubscription = false;
      _premiumExpiresAt = null;
      _expiryTimer?.cancel();
      await _deleteCachedEntitlement(userId);
      _issue = PremiumBillingIssue.subscriptionInactive;
      _notifyListeners();
      return false;
    }

    await _secureStorage.write(key: _tokenKey(userId), value: purchaseToken);
    await _secureStorage.write(
      key: _expiryKey(userId),
      value: expiresAt.millisecondsSinceEpoch.toString(),
    );
    _setActiveEntitlement(expiresAt);
    _issue = null;
    _notifyListeners();
    return true;
  }

  Future<void> _completePurchaseIfNeeded(PurchaseDetails purchase) async {
    if (!purchase.pendingCompletePurchase) return;
    try {
      await _store.completePurchase(purchase);
    } catch (error) {
      debugPrint('Google Play purchase completion failed: $error');
      _issue = PremiumBillingIssue.purchaseFailed;
    }
  }

  void _setActiveEntitlement(DateTime expiry) {
    _premiumExpiresAt = expiry;
    _hasActiveSubscription = expiry.isAfter(DateTime.now());
    _expiryTimer?.cancel();
    if (_hasActiveSubscription) {
      _expiryTimer = Timer(expiry.difference(DateTime.now()), () {
        _hasActiveSubscription = false;
        _premiumExpiresAt = null;
        _notifyListeners();
      });
    }
    _notifyListeners();
  }

  Future<void> _deleteCachedEntitlement(String userId) async {
    await _secureStorage.delete(key: _tokenKey(userId));
    await _secureStorage.delete(key: _expiryKey(userId));
  }

  String _tokenKey(String userId) => '$_tokenStoragePrefix$userId';
  String _expiryKey(String userId) => '$_expiryStoragePrefix$userId';

  void _setIssue(PremiumBillingIssue issue) {
    _issue = issue;
    _notifyListeners();
  }

  void _notifyListeners() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _expiryTimer?.cancel();
    _purchaseSubscription?.cancel();
    _httpClient.close();
    super.dispose();
  }
}
