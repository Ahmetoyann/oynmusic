import 'dart:io';
import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:muzik_app/pages/search_page.dart';
import 'package:muzik_app/pages/trend_page.dart';
import 'package:muzik_app/pages/downloads_page.dart';
import 'package:muzik_app/pages/offline_downloads_page.dart';
import 'package:muzik_app/pages/profile_page.dart';
import 'package:muzik_app/providers/song_provider.dart';
import 'package:muzik_app/widgets/mini_player.dart';
import 'package:provider/provider.dart';
import 'package:muzik_app/providers/theme_provider.dart';
import 'package:muzik_app/providers/language_provider.dart';
import 'package:muzik_app/providers/auth_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:muzik_app/firebase_options.dart'; // Dosyayı import edin
import 'package:muzik_app/pages/login_page.dart';
import 'package:muzik_app/pages/player_page.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:muzik_app/pages/splash_screen.dart';
import 'package:muzik_app/custom_icons.dart';
import 'package:muzik_app/pages/onboarding_page.dart';
import 'package:muzik_app/pages/initial_artists_page.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:muzik_app/widgets/custom_snack_bar.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:muzik_app/widgets/custom_bottom_sheet.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:muzik_app/widgets/review_bottom_sheet.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:muzik_app/utils/responsive.dart';
import 'package:muzik_app/widgets/premium_offer_sheet.dart';
import 'package:muzik_app/widgets/premium_sparkles.dart';

// Global Navigator Key
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

final GlobalKey<MainScreenState> mainScreenKey = GlobalKey<MainScreenState>();
final GlobalKey<DownloadsPageState> downloadsPageKey =
    GlobalKey<DownloadsPageState>();

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Arkaplanda gelen bildirim işlemleri
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Zaman dilimini (Timezone) başlatıyoruz (Planlanmış bildirimler için)
  tz.initializeTimeZones();
  try {
    final dynamic localTz = await FlutterTimezone.getLocalTimezone();
    if (localTz is String) {
      tz.setLocalLocation(tz.getLocation(localTz));
    } else {
      // Trying to get timezone from unknown object or fallback to Europe/Istanbul
      try {
        final String tzName = localTz.toString(); // or some other property
        tz.setLocalLocation(tz.getLocation(tzName));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
      }
    }
  } catch (e) {
    debugPrint("Zaman dilimi alınamadı: $e");
    try {
      tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
    } catch (e) {
      debugPrint("Varsayılan zaman dilimi ayarlanamadı: $e");
    }
  }

  // Hem üst durum çubuğunu hem de alt navigasyon tuşlarını gösterir
  // NOT: Android'de şeffaf olabilmesi için edgeToEdge modunun setSystemUIOverlayStyle'dan ÖNCE çağrılması gerekir!
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Durum çubuğu (şarj, saat vb.) görünür olsun ve arkaplanla uyumlu olsun
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  if (Platform.isAndroid || Platform.isIOS) {
    MobileAds.instance.initialize();
  }
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform, // Güncel ayarları kullan
    );
    // Arkaplan bildirim dinleyicisini kaydet
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Herkesi all_users konusuna abone yap (Bildirimler için)
    // Await kullanmıyoruz çünkü ağ bağlantısı yavaş/kopuk olduğunda runApp'i bloke edip beyaz ekranda bırakabiliyor.
    FirebaseMessaging.instance.subscribeToTopic('all_users').catchError((e) {
      debugPrint("all_users konusuna abone olunamadı: $e");
    });
  } catch (e) {
    debugPrint("Firebase başlatılamadı: $e");
  }
  final prefs = await SharedPreferences.getInstance();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => AuthProvider()),
        ChangeNotifierProvider(create: (context) => ThemeProvider(prefs)),
        ChangeNotifierProvider(create: (context) => LanguageProvider(prefs)),
        ChangeNotifierProxyProvider<AuthProvider, SongProvider>(
          create: (context) => SongProvider(),
          update: (context, auth, songProvider) =>
              songProvider!..updateUser(auth.user),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final languageProvider = context.watch<LanguageProvider>();

    return MaterialApp(
      title: 'OYN',
      navigatorKey: navigatorKey, // Global key'i atıyoruz
      theme: ThemeData.dark().copyWith(
        textTheme: GoogleFonts.montserratTextTheme(ThemeData.dark().textTheme),
        primaryColor: themeProvider.primaryColor,
        scaffoldBackgroundColor: themeProvider.backgroundColor,
        colorScheme: ColorScheme.dark(
          primary: themeProvider.primaryColor,
          secondary: themeProvider.primaryColor,
          surface: Colors.grey.shade900,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFF121212),
          elevation: 0,
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
          titleTextStyle: GoogleFonts.montserrat(
            color: themeProvider.primaryColor,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
          iconTheme: IconThemeData(color: themeProvider.primaryColor),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.grey.shade800,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          hintStyle: TextStyle(color: Colors.grey.shade400),
        ),
      ),
      supportedLocales: const [
        Locale('en'),
        Locale('tr'),
        Locale('fr'),
        Locale('de'),
        Locale('es'),
        Locale('ar'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      locale: Locale(languageProvider.currentLanguage),
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        // ConnectionManager ile sarmalıyoruz
        final wrappedChild = CardTheme(
          color: Colors.transparent,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide.none,
          ),
          child: child!,
        );
        return Directionality(
          textDirection:
              languageProvider.isRTL ? TextDirection.rtl : TextDirection.ltr,
          child: ConnectionManager(child: wrappedChild),
        );
      },
      home: const SplashScreen(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> with WidgetsBindingObserver {
  bool? _seenOnboarding;
  bool _isDialogShowing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkOnboarding();
    _requestPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Uygulama ayarlardan geri döndüğünde (Resumed) tetiklenir
    if (state == AppLifecycleState.resumed) {
      if (_isDialogShowing) {
        _checkPermissionsStatus();
      }
      final context = navigatorKey.currentContext;
      if (context != null) {
        unawaited(
          context.read<SongProvider>().refreshPremiumSubscriptionStatus(),
        );
      }
    }
  }

  Future<void> _requestPermissions() async {
    List<Permission> permissions = [];
    if (!kIsWeb) {
      if (Platform.isAndroid) {
        permissions = [
          Permission.storage,
          Permission.audio,
          Permission.notification,
        ];
      } else if (Platform.isIOS) {
        // iOS için bildirim izni istenir (uygulamanızın özelliklerine göre eklenebilir)
        permissions = [Permission.notification];
      }
    }

    if (permissions.isEmpty) return;

    Map<Permission, PermissionStatus> statuses = await permissions.request();

    bool isPermanentlyDenied = false;
    statuses.forEach((permission, status) {
      // Android 13 ve üstü cihazlarda storage otomatik reddedilir. Eğer audio izni verildiyse bunu yoksayabiliriz.
      if (!kIsWeb &&
          Platform.isAndroid &&
          permission == Permission.storage &&
          statuses[Permission.audio]?.isGranted == true) {
        return;
      }
      if (status.isPermanentlyDenied) {
        isPermanentlyDenied = true;
      }
    });

    if (isPermanentlyDenied && mounted && !_isDialogShowing) {
      _isDialogShowing = true;
      showDialog(
        context: context,
        barrierDismissible: false, // Kullanıcı tıklayana kadar kapanmasın
        builder: (BuildContext context) {
          final langProvider = context.read<LanguageProvider>();

          return AlertDialog(
            backgroundColor: Colors.grey.shade900,
            title: Text(
              langProvider.t('permission_required'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              langProvider.t('permission_desc'),
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: Text(
                  langProvider.t('cancel'),
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor:
                      Theme.of(context).primaryColor.computeLuminance() > 0.5
                          ? Colors.black
                          : Colors.white,
                ),
                onPressed: () {
                  openAppSettings(); // Uygulama ayarlarına yönlendirir
                  // Dialog'u açık bırakıyoruz, ayarlardan dönünce lifecycle ile kapanacak
                },
                child: Text(langProvider.t('open_settings')),
              ),
            ],
          );
        },
      ).then((_) {
        _isDialogShowing = false;
      });
    }
  }

  Future<void> _checkPermissionsStatus() async {
    List<Permission> permissions = [];
    if (!kIsWeb) {
      if (Platform.isAndroid) {
        permissions = [
          Permission.storage,
          Permission.audio,
          Permission.notification,
        ];
      } else if (Platform.isIOS) {
        permissions = [Permission.notification];
      }
    }

    bool hasDenied = false;
    for (var p in permissions) {
      var status = await p.status;
      if (!kIsWeb &&
          Platform.isAndroid &&
          p == Permission.storage &&
          await Permission.audio.status.isGranted) {
        continue;
      }
      // İzin kalıcı olarak reddedilmişse veya hala reddediliyorsa
      if (status.isPermanentlyDenied || status.isDenied) {
        hasDenied = true;
        break;
      }
    }

    // Eğer reddedilen bir izin kalmadıysa ve uyarı penceresi açıksa otomatik kapat
    if (!hasDenied && _isDialogShowing && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _checkOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _seenOnboarding = prefs.getBool('seenOnboarding') ?? false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_seenOnboarding == null)
      return const AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(backgroundColor: Color(0xFF121212)),
      );

    if (!_seenOnboarding!) {
      return OnboardingPage(
        onCompleted: () {
          setState(() {
            _seenOnboarding = true;
          });
        },
      );
    }

    final songProvider = context.watch<SongProvider>();

    if (songProvider.isFirebaseLoggedIn) {
      if (songProvider.isSyncingUserData) {
        return const AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
          ),
          child: Scaffold(
            backgroundColor: Color(0xFF121212),
            body: Center(child: CircularProgressIndicator(color: Colors.white)),
          ),
        );
      }

      if (!songProvider.seenInitialArtists) {
        return InitialArtistsPage(onCompleted: () {});
      }
    }

    // Oturum açılmışsa (ve sanatçı seçimi görülmüşse/eşlenmişse) VEYA misafir ise Ana Ekrana git
    if ((songProvider.isFirebaseLoggedIn && songProvider.seenInitialArtists) ||
        songProvider.isGuest) {
      return MainScreen(key: mainScreenKey);
    }

    // Aksi halde Giriş Sayfasına git
    return const LoginPage();
  }
}

class MainScreen extends StatefulWidget {
  final int initialIndex;
  const MainScreen({super.key, this.initialIndex = 0});

  @override
  State<MainScreen> createState() => MainScreenState();
}

class MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  late List<ScrollController> _scrollControllers;
  late List<Widget> _pages;
  Timer? _reviewTimer;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex == 4 ? 3 : widget.initialIndex;

    _scrollControllers = [
      ScrollController(),
      ScrollController(),
      ScrollController(),
      ScrollController(),
    ];

    _pages = [
      PrimaryScrollController(
        controller: _scrollControllers[0],
        child: const TrendPage(),
      ),
      PrimaryScrollController(
        controller: _scrollControllers[1],
        child: SearchPage(key: SearchPage.pageKey),
      ),
      PrimaryScrollController(
        controller: _scrollControllers[2],
        child: DownloadsPage(key: downloadsPageKey),
      ),
      PrimaryScrollController(
        controller: _scrollControllers[3],
        child: const ProfilePage(),
      ),
    ];

    // Çerçeve çizimi (render) bittikten sonra güncelleme kontrolünü güvenle yapıyoruz (1. Madde)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdate();
    });

    _checkAppLaunchesAndReview();
  }

  Future<void> _checkAppLaunchesAndReview() async {
    final prefs = await SharedPreferences.getInstance();
    final hasSeenReview = prefs.getBool('has_seen_review') ?? false;

    if (!hasSeenReview) {
      int launchCount = prefs.getInt('app_launch_count') ?? 0;
      launchCount++;
      await prefs.setInt('app_launch_count', launchCount);

      if (launchCount >= 2) {
        // Uygulamanın tamamen yüklenmesi için kısa bir süre bekle
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) {
          ReviewBottomSheet.show(context);
        }
      }
    }
  }

  @override
  void dispose() {
    for (var c in _scrollControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void switchToTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _onItemTapped(int index) {
    debugPrint('BottomNav tapped: $index');
    final hasPremiumAccess = context.read<SongProvider>().hasPremiumAccess;
    if (!hasPremiumAccess && index == 3) {
      PremiumOfferSheet.show(context);
      return;
    }

    final pageIndex = !hasPremiumAccess && index == 4 ? 3 : index;
    if (_selectedIndex == pageIndex) {
      // Sayfa zaten aktifse pürüzsüz bir şekilde en tepeye kaydır
      if (_scrollControllers[pageIndex].hasClients) {
        _scrollControllers[pageIndex].animateTo(
          0.0,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutQuart,
        );
      }
    } else {
      setState(() {
        _selectedIndex = pageIndex;
      });
    }
  }

  /// Firebase üzerinden güncelleme kontrolü yapar
  Future<void> _checkForUpdate() async {
    final langProvider = context.read<LanguageProvider>();
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;

      final remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(minutes: 1),
          minimumFetchInterval: const Duration(
            seconds: 0,
          ), // Anında test edebilmek için 0 (Sıfır) yapıldı
        ),
      );

      await remoteConfig.fetchAndActivate();

      final latestVersion = remoteConfig.getString('latest_version');
      final forceUpdate = remoteConfig.getBool('force_update');
      final updateMessage = remoteConfig.getString('update_message');
      final storeUrl = remoteConfig.getString('store_url');

      if (latestVersion.isNotEmpty) {
        final currentParts =
            currentVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();
        final latestParts =
            latestVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();

        bool hasUpdate = false;
        for (int i = 0; i < latestParts.length; i++) {
          final c = i < currentParts.length ? currentParts[i] : 0;
          final l = latestParts[i];
          if (l > c) {
            hasUpdate = true;
            break;
          }
          if (l < c) break;
        }

        if (hasUpdate && mounted) {
          showDialog(
            context: context,
            barrierDismissible:
                !forceUpdate, // Zorunluysa dışarı tıklayarak kapatılamaz
            barrierColor: Colors.black.withOpacity(
              0.8,
            ), // Arka planı şık bir şekilde karartır
            builder: (context) => PopScope(
              canPop: !forceUpdate, // Zorunluysa geri tuşuyla da kapatılamaz
              child: Dialog(
                backgroundColor: Colors.transparent,
                elevation: 0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E1E),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.1),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              Theme.of(context).primaryColor.withOpacity(0.2),
                          blurRadius: 40,
                          spreadRadius: -10,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Modern İkon Başlığı
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).primaryColor.withOpacity(0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.rocket_launch_rounded,
                            color: Theme.of(context).primaryColor,
                            size: 48,
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Başlık
                        Text(
                          langProvider.t('new_version_ready'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Açıklama Metni
                        Text(
                          updateMessage.isNotEmpty
                              ? updateMessage
                              : langProvider.t('update_message_default'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 32),
                        // Tam Genişlikte Güncelle Butonu
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).primaryColor,
                              foregroundColor: Theme.of(
                                        context,
                                      ).primaryColor.computeLuminance() >
                                      0.5
                                  ? Colors.black
                                  : Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              elevation: 8,
                              shadowColor: Theme.of(
                                context,
                              ).primaryColor.withOpacity(0.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () async {
                              final url = storeUrl.isNotEmpty
                                  ? storeUrl
                                  : 'https://play.google.com/store/apps/details?id=com.ahmed.oyn_music';
                              final uri = Uri.parse(url);
                              if (await canLaunchUrl(uri)) {
                                await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                              }
                            },
                            child: Text(
                              langProvider.t('update_now'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        // Daha Sonra Butonu (Zorunlu değilse)
                        if (!forceUpdate) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              onPressed: () => Navigator.pop(context),
                              style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Text(
                                langProvider.t('later'),
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Güncelleme kontrol hatası: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;
    final isWide = Responsive.isTabletOrLandscape(context);
    final authProvider = context.watch<AuthProvider>();
    final profilePhotoUrl = authProvider.user?.photoURL;
    final hasConnection = context.select<SongProvider, bool>(
      (p) => p.hasConnection,
    );
    final hasPremiumAccess = context.select<SongProvider, bool>(
      (p) => p.hasPremiumAccess,
    );
    final langProvider = context.watch<LanguageProvider>();

    // Eğer bağlantı yoksa YALNIZCA bu ekranı göster
    if (!hasConnection) {
      return const OfflineDownloadsPage(isDirectOffline: true);
    }

    return PopScope(
        canPop: false,
        onPopInvoked: (didPop) {
          if (didPop) return;

          if (_selectedIndex != 0) {
            _onItemTapped(0);
          } else {
            CustomBottomSheet.show(
              context: context,
              title: langProvider.currentLanguage == 'tr' ? 'Çıkış' : 'Exit',
              message: langProvider.currentLanguage == 'tr'
                  ? 'Uygulamadan çıkmak istediğinize emin misiniz?'
                  : 'Are you sure you want to exit the app?',
              primaryButtonText: langProvider.currentLanguage == 'tr'
                  ? 'Evet, Çık'
                  : 'Yes, Exit',
              primaryButtonColor: Colors.redAccent,
              secondaryButtonText: langProvider.t('cancel'),
              onPrimaryButtonTap: () {
                SystemNavigator.pop();
              },
            );
          }
        },
        child: Scaffold(
          extendBody: true,
          body: Stack(
            children: [
              IndexedStack(
                index: _selectedIndex,
                children: _pages,
              ),
            ],
          ),
          bottomNavigationBar: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                Positioned(
                  top: -48,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withOpacity(0.7),
                            Colors.black.withOpacity(0.5),
                            Colors.black.withOpacity(0.4),
                            Colors.black.withOpacity(0.0),
                          ],
                          stops: const [0.0, 0.3, 0.6, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  bottom: true,
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const MiniPlayer(),
                      Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isWide ? 520 : double.infinity,
                          ),
                          child: Padding(
                            padding: isWide
                                ? const EdgeInsets.symmetric(horizontal: 16)
                                : const EdgeInsets.fromLTRB(24, 0, 24, 0),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(100),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 20,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(100),
                                child: BackdropFilter(
                                  filter:
                                      ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 2, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.1),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.16),
                                        width: 1,
                                      ),
                                      borderRadius: BorderRadius.circular(100),
                                    ),
                                    child: Row(
                                      children: List.generate(
                                          hasPremiumAccess ? 4 : 5, (index) {
                                        final isProfileItem = hasPremiumAccess
                                            ? index == 3
                                            : index == 4;
                                        final isSelected = isProfileItem
                                            ? _selectedIndex == 3
                                            : index < 3 &&
                                                _selectedIndex == index;

                                        String iconStr;
                                        if (index == 0) {
                                          iconStr = CustomIcons.trending;
                                        } else if (index == 1) {
                                          iconStr = isSelected
                                              ? CustomIcons.searchActive
                                              : CustomIcons.search;
                                        } else if (index == 2) {
                                          iconStr =
                                              CustomIcons.downloadingRounded;
                                        } else {
                                          iconStr = '';
                                        }

                                        return Expanded(
                                          child: GestureDetector(
                                            onTap: () => _onItemTapped(index),
                                            behavior: HitTestBehavior.opaque,
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                  milliseconds: 300),
                                              curve: Curves.easeOutQuint,
                                              height: 48,
                                              decoration: BoxDecoration(
                                                color: isSelected
                                                    ? Colors.white
                                                        .withOpacity(0.2)
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(50),
                                              ),
                                              child: Center(
                                                child: isProfileItem
                                                    ? Container(
                                                        width: 24,
                                                        height: 24,
                                                        padding: isSelected
                                                            ? const EdgeInsets
                                                                .all(2)
                                                            : EdgeInsets.zero,
                                                        decoration:
                                                            BoxDecoration(
                                                          shape:
                                                              BoxShape.circle,
                                                          border: isSelected
                                                              ? Border.all(
                                                                  color:
                                                                      primaryColor,
                                                                  width: 1,
                                                                )
                                                              : null,
                                                        ),
                                                        child: ClipOval(
                                                          child: profilePhotoUrl ==
                                                                      null ||
                                                                  profilePhotoUrl
                                                                      .isEmpty
                                                              ? Container(
                                                                  color: Colors
                                                                      .grey
                                                                      .shade800,
                                                                  alignment:
                                                                      Alignment
                                                                          .center,
                                                                  child: Icon(
                                                                    Icons
                                                                        .person,
                                                                    size: 22,
                                                                    color: isSelected
                                                                        ? primaryColor
                                                                        : Colors
                                                                            .white
                                                                            .withOpacity(0.7),
                                                                  ),
                                                                )
                                                              : profilePhotoUrl
                                                                      .startsWith(
                                                                          'http')
                                                                  ? Image
                                                                      .network(
                                                                      profilePhotoUrl,
                                                                      fit: BoxFit
                                                                          .cover,
                                                                      errorBuilder: (context,
                                                                              error,
                                                                              stackTrace) =>
                                                                          const Icon(
                                                                        Icons
                                                                            .person,
                                                                        size:
                                                                            22,
                                                                        color: Colors
                                                                            .white70,
                                                                      ),
                                                                    )
                                                                  : Image.file(
                                                                      File(
                                                                          profilePhotoUrl),
                                                                      fit: BoxFit
                                                                          .cover,
                                                                      errorBuilder: (context,
                                                                              error,
                                                                              stackTrace) =>
                                                                          const Icon(
                                                                        Icons
                                                                            .person,
                                                                        size:
                                                                            22,
                                                                        color: Colors
                                                                            .white70,
                                                                      ),
                                                                    ),
                                                        ),
                                                      )
                                                    : !hasPremiumAccess &&
                                                            index == 3
                                                        ? const PremiumSparkles(
                                                            size: 25,
                                                          )
                                                        : CustomIcons.svgIcon(
                                                            iconStr,
                                                            color: isSelected
                                                                ? primaryColor
                                                                : Colors.white
                                                                    .withOpacity(
                                                                        0.4),
                                                            size: isSelected
                                                                ? 28
                                                                : 24,
                                                          ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
        ));
  }
}

/// İnternet bağlantısını dinleyen ve BottomSheet gösteren widget
class ConnectionManager extends StatefulWidget {
  final Widget child;
  const ConnectionManager({super.key, required this.child});

  @override
  State<ConnectionManager> createState() => _ConnectionManagerState();
}

class _ConnectionManagerState extends State<ConnectionManager> {
  bool _wasDisconnected = false;

  @override
  Widget build(BuildContext context) {
    // Provider'dan bağlantı durumunu dinle
    final hasConnection = context.select<SongProvider, bool>(
      (p) => p.hasConnection,
    );
    final langProvider = context.watch<LanguageProvider>();

    if (!hasConnection) {
      _wasDisconnected = true;
    } else if (hasConnection && _wasDisconnected) {
      _wasDisconnected = false;
      // Bağlantı geri geldiğinde modern snackbar göster
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigatorKey.currentContext != null) {
          CustomSnackBar.showSuccess(
            context: navigatorKey.currentContext!,
            message: langProvider.t('connection_restored'),
          );
        }
      });
    }

    return widget.child;
  }
}
