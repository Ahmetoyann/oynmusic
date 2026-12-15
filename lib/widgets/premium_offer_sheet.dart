import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:muzik_app/providers/language_provider.dart';
import 'package:muzik_app/providers/song_provider.dart';
import 'package:muzik_app/pages/login_page.dart';
import 'package:muzik_app/utils/premium_billing_issue_message.dart';
import 'package:muzik_app/widgets/premium_badge.dart';
import 'package:muzik_app/widgets/premium_sparkles.dart';

enum PremiumOfferFeature { downloads, appearance, audio }

class PremiumOfferSheet {
  static Future<void> show(
    BuildContext context, {
    PremiumOfferFeature? highlightedFeature,
  }) async {
    if (context.read<SongProvider>().hasPremiumAccess) return;

    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: true,
        pageBuilder: (context, animation, secondaryAnimation) =>
            _PremiumOfferContent(highlightedFeature: highlightedFeature),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final tween = Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic));
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
      ),
    );
  }
}

class _PremiumOfferContent extends StatelessWidget {
  const _PremiumOfferContent({this.highlightedFeature});

  final PremiumOfferFeature? highlightedFeature;

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageProvider>();
    final songProvider = context.watch<SongProvider>();
    final accent = Theme.of(context).primaryColor;
    final isBillingActionInProgress =
        songProvider.isPremiumPurchaseInProgress ||
            songProvider.isPremiumRestoreInProgress;

    return Scaffold(
      backgroundColor: const Color(0xFF151515),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.pop(context),
                    icon:
                        const Icon(Icons.close_rounded, color: Colors.white70),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                    child: Column(
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent.withValues(alpha: 0.13),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.45),
                            ),
                          ),
                          child: const PremiumSparkles(size: 38),
                        ),
                        const SizedBox(height: 18),
                        const PremiumBadge(width: 132, height: 38),
                        const SizedBox(height: 14),
                        Text(
                          language.t('premium_title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          language.t('premium_subtitle'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 15,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 26),
                        _BenefitTile(
                          icon: Icons.download_rounded,
                          title: language.t('premium_downloads_title'),
                          description: language.t('premium_downloads_desc'),
                          highlighted: highlightedFeature ==
                              PremiumOfferFeature.downloads,
                        ),
                        const SizedBox(height: 10),
                        _BenefitTile(
                          icon: Icons.palette_rounded,
                          title: language.t('premium_themes_title'),
                          description: language.t('premium_themes_desc'),
                          highlighted: highlightedFeature ==
                              PremiumOfferFeature.appearance,
                        ),
                        const SizedBox(height: 10),
                        _BenefitTile(
                          icon: Icons.graphic_eq_rounded,
                          title: language.t('premium_audio_title'),
                          description: language.t('premium_audio_desc'),
                          highlighted:
                              highlightedFeature == PremiumOfferFeature.audio,
                        ),
                        if (highlightedFeature ==
                            PremiumOfferFeature.audio) ...[
                          const SizedBox(height: 16),
                          _LockedToolRow(
                            title: language.t('premium_eq_profiles'),
                          ),
                          _LockedToolRow(
                            title: language.t('premium_crossfade'),
                          ),
                          _LockedToolRow(
                            title: language.t('premium_normalization'),
                          ),
                        ],
                        if (highlightedFeature ==
                            PremiumOfferFeature.appearance) ...[
                          const SizedBox(height: 16),
                          _LockedToolRow(
                            title: 'Midnight  ·  Ocean  ·  Aurora',
                          ),
                          _LockedToolRow(
                            title: language.t('premium_player_looks'),
                          ),
                          _LockedToolRow(
                            title: language.t('premium_saved_looks'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: accent.computeLuminance() > 0.5
                                ? Colors.black
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: isBillingActionInProgress ||
                                  songProvider.isPremiumBillingLoading ||
                                  !songProvider.isPremiumBillingSupported ||
                                  songProvider.hasPremiumAccess
                              ? null
                              : () {
                                  if (!songProvider.isFirebaseUserSignedIn) {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const LoginPage(),
                                      ),
                                    );
                                  } else if (songProvider.premiumMonthlyPrice ==
                                      null) {
                                    songProvider.reloadPremiumProducts();
                                  } else {
                                    songProvider.purchasePremiumSubscription();
                                  }
                                },
                          child: songProvider.isPremiumPurchaseInProgress ||
                                  songProvider.isPremiumBillingLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : Text(
                                  songProvider.hasPremiumAccess
                                      ? language.t('premium_active')
                                      : !songProvider.isFirebaseUserSignedIn
                                          ? language.t('premium_sign_in_to_buy')
                                          : songProvider.premiumMonthlyPrice ==
                                                  null
                                              ? language
                                                  .t('premium_reload_store')
                                              : '${language.t('premium_get')}  ·  '
                                                  '${songProvider.premiumMonthlyPrice} / '
                                                  '${language.t('premium_month')}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                      if (!songProvider.isFirebaseUserSignedIn) ...[
                        const SizedBox(height: 8),
                        Text(
                          language.t('premium_account_required'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 11,
                          ),
                        ),
                      ],
                      if (songProvider.premiumBillingIssue != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          premiumBillingIssueMessage(
                            language,
                            songProvider.premiumBillingIssue!,
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.orange.shade200,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (songProvider.premiumMonthlyPrice != null &&
                          songProvider.isFirebaseUserSignedIn) ...[
                        const SizedBox(height: 6),
                        Text(
                          language.t('premium_auto_renewal'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 11,
                          ),
                        ),
                      ],
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          language.t('premium_continue_free'),
                          style: TextStyle(color: Colors.grey.shade400),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

}

class PremiumOfferCard extends StatelessWidget {
  const PremiumOfferCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageProvider>();
    final accent = Theme.of(context).primaryColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: [
                accent.withValues(alpha: 0.17),
                const Color(0xFF1D1D1D),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: accent.withValues(alpha: 0.32)),
          ),
          child: Row(
            children: [
              const PremiumSparkles(size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PremiumBadge(width: 92, height: 24),
                    const SizedBox(height: 4),
                    Text(
                      language.t('premium_subtitle'),
                      style: TextStyle(
                        color: Colors.grey.shade300,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_ios_rounded,
                  color: Colors.white54, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _LockedToolRow extends StatelessWidget {
  const _LockedToolRow({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).primaryColor;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded, color: accent, size: 17),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitTile extends StatelessWidget {
  const _BenefitTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.highlighted,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).primaryColor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: highlighted
            ? accent.withValues(alpha: 0.09)
            : Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: highlighted
              ? accent.withValues(alpha: 0.6)
              : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: accent),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (highlighted) Icon(Icons.lock_rounded, color: accent, size: 18),
        ],
      ),
    );
  }
}
