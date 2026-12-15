import 'package:muzik_app/providers/language_provider.dart';
import 'package:muzik_app/services/play_billing_service.dart';

String premiumBillingIssueMessage(
  LanguageProvider language,
  PremiumBillingIssue issue,
) {
  return switch (issue) {
    PremiumBillingIssue.storeUnavailable =>
      language.t('premium_billing_store_unavailable'),
    PremiumBillingIssue.productUnavailable =>
      language.t('premium_billing_product_unavailable'),
    PremiumBillingIssue.loginRequired =>
      language.t('premium_billing_login_required'),
    PremiumBillingIssue.purchaseFailed =>
      language.t('premium_billing_purchase_failed'),
    PremiumBillingIssue.verificationFailed =>
      language.t('premium_billing_verification_failed'),
    PremiumBillingIssue.subscriptionInactive =>
      language.t('premium_billing_subscription_inactive'),
    PremiumBillingIssue.restoreFailed =>
      language.t('premium_billing_restore_failed'),
    PremiumBillingIssue.manageFailed =>
      language.t('premium_billing_manage_failed'),
  };
}
