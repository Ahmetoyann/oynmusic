import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:muzik_app/providers/song_provider.dart';
import 'package:muzik_app/providers/auth_provider.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:muzik_app/providers/theme_provider.dart';
import 'package:muzik_app/providers/language_provider.dart';
import 'package:muzik_app/widgets/custom_bottom_sheet.dart';
import 'package:muzik_app/widgets/custom_snack_bar.dart';
import 'package:muzik_app/widgets/custom_app_bar.dart';
import 'package:muzik_app/widgets/brand_logo.dart';
import 'package:muzik_app/widgets/premium_offer_sheet.dart';
import 'package:muzik_app/widgets/premium_sparkles.dart';
import 'package:muzik_app/custom_icons.dart';
import 'package:muzik_app/widgets/mini_player.dart';
import 'package:muzik_app/pages/login_page.dart';
import 'package:muzik_app/pages/player_page.dart';
import 'package:muzik_app/pages/premium_appearance_page.dart';
import 'package:muzik_app/pages/premium_audio_tools_page.dart';
import 'package:muzik_app/services/play_billing_service.dart';
import 'package:muzik_app/utils/premium_billing_issue_message.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:muzik_app/utils/responsive.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late Future<PackageInfo> _packageInfoFuture;

  @override
  void initState() {
    super.initState();
    _packageInfoFuture = PackageInfo.fromPlatform();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final languageProvider = context.watch<LanguageProvider>();
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;

    // Performans için watch yerine select kullanıyoruz (sürekli rebuild olmaması için)
    final hasCurrentSong =
        context.select<SongProvider, bool>((p) => p.currentSong != null);
    final isSleepTimerActive =
        context.select<SongProvider, bool>((p) => p.isSleepTimerActive);
    final sleepTimerEndTime =
        context.select<SongProvider, DateTime?>((p) => p.sleepTimerEndTime);
    final downloadQuality =
        context.select<SongProvider, String>((p) => p.downloadQuality);
    final hasPremiumAccess =
        context.select<SongProvider, bool>((p) => p.hasPremiumAccess);
    final isPremiumBillingSupported =
        context.select<SongProvider, bool>((p) => p.isPremiumBillingSupported);
    final isFirebaseUserSignedIn =
        context.select<SongProvider, bool>((p) => p.isFirebaseUserSignedIn);
    final isPremiumRestoreInProgress =
        context.select<SongProvider, bool>((p) => p.isPremiumRestoreInProgress);
    final premiumBillingIssue =
        context.select<SongProvider, PremiumBillingIssue?>(
            (p) => p.premiumBillingIssue);

    const textColor = Colors.white;
    final subTextColor = Colors.grey.shade600;
    final isTablet = Responsive.isTabletOrLandscape(context);

    return Scaffold(
      extendBody: true,
      appBar: CustomAppBar(
        title: languageProvider.t('settings'),
        centerTitle: true,
        showLeading: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isTablet ? 720 : double.infinity,
          ),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              isTablet ? 24 : 16,
              16,
              isTablet ? 24 : 16,
              (hasCurrentSong ? 160.0 : 40.0) +
                  MediaQuery.of(context).padding.bottom,
            ),
            children: [
              const _UpdateCheckButton(),
              // Dil Ayarları
              _buildSectionHeader(context, languageProvider.t('language')),
              _buildSettingsCard(
                context,
                children: [
                  ListTile(
                    leading: _buildLeadingIcon(
                      Colors.blueGrey,
                      const Icon(
                        Icons.language_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    title: Text(
                      languageProvider.t('language'),
                      style: const TextStyle(color: textColor),
                    ),
                    subtitle: Text(
                      languageProvider.getCurrentLanguageName(),
                      style: TextStyle(color: subTextColor, fontSize: 12),
                    ),
                    trailing: Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.grey.shade600,
                      size: 14,
                    ),
                    onTap: () => _showLanguageFullScreen(context),
                  ),
                ],
              ),

              // 1. Görünüm Ayarları
              _buildSectionHeader(
                context,
                languageProvider.t('appearance') ?? 'Görünüm',
              ),
              _buildSettingsCard(
                context,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _buildLeadingIcon(
                              Theme.of(context).primaryColor,
                              const Icon(
                                Icons.color_lens_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    languageProvider.t('theme_color'),
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    languageProvider.t('theme_color_desc'),
                                    style: TextStyle(
                                      color: subTextColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 60,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _buildColorOption(context, Colors.white),
                              _buildColorOption(context, Colors.amber),
                              _buildColorOption(context, Colors.green),
                              _buildColorOption(context, Colors.teal),
                              _buildColorOption(context, Colors.cyan),
                              _buildColorOption(context, Colors.lightBlue),
                              _buildColorOption(context, Colors.blue),
                              _buildColorOption(context, Colors.indigo),
                              _buildColorOption(context, Colors.deepPurple),
                              _buildColorOption(context, Colors.purple),
                              _buildColorOption(context, Colors.pink),
                              _buildColorOption(context, Colors.red),
                              _buildColorOption(
                                  context, const Color(0xFF8B0000)),
                              _buildColorOption(context, Colors.deepOrange),
                              _buildColorOption(context, Colors.orange),
                              _buildColorOption(
                                context,
                                const Color.fromARGB(255, 101, 144, 32),
                              ),
                              _buildColorOption(context, Colors.yellow),
                              _buildColorOption(context, Colors.brown),
                              _buildColorOption(context, Colors.blueGrey),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (!hasPremiumAccess)
                          PremiumOfferCard(
                            onTap: () => PremiumOfferSheet.show(
                              context,
                              highlightedFeature:
                                  PremiumOfferFeature.appearance,
                            ),
                          ),
                        const SizedBox(height: 18),
                        Text(
                          languageProvider.t(
                            hasPremiumAccess
                                ? 'premium_active'
                                : 'premium_appearance_preview',
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          languageProvider.t(
                            hasPremiumAccess
                                ? 'premium_theme_packs_desc'
                                : 'premium_appearance_desc',
                          ),
                          style: TextStyle(
                            color: subTextColor,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 118,
                          child: Row(
                            children: [
                              Expanded(
                                child: _PremiumThemePreview(
                                  name: 'Midnight',
                                  colors: const [
                                    Color(0xFF090B1A),
                                    Color(0xFF635BFF),
                                  ],
                                  isLocked: !hasPremiumAccess,
                                  onTap: hasPremiumAccess
                                      ? () => context
                                          .read<ThemeProvider>()
                                          .applyPremiumThemePreset('midnight')
                                      : () => PremiumOfferSheet.show(
                                            context,
                                            highlightedFeature:
                                                PremiumOfferFeature.appearance,
                                          ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _PremiumThemePreview(
                                  name: 'Ocean',
                                  colors: const [
                                    Color(0xFF062C3A),
                                    Color(0xFF00B8D9),
                                  ],
                                  isLocked: !hasPremiumAccess,
                                  onTap: hasPremiumAccess
                                      ? () => context
                                          .read<ThemeProvider>()
                                          .applyPremiumThemePreset('ocean')
                                      : () => PremiumOfferSheet.show(
                                            context,
                                            highlightedFeature:
                                                PremiumOfferFeature.appearance,
                                          ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _PremiumThemePreview(
                                  name: 'Aurora',
                                  colors: const [
                                    Color(0xFF26113D),
                                    Color(0xFFFF5DA2),
                                  ],
                                  isLocked: !hasPremiumAccess,
                                  onTap: hasPremiumAccess
                                      ? () => context
                                          .read<ThemeProvider>()
                                          .applyPremiumThemePreset('aurora')
                                      : () => PremiumOfferSheet.show(
                                            context,
                                            highlightedFeature:
                                                PremiumOfferFeature.appearance,
                                          ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        _PremiumSettingsTile(
                          icon: Icons.album_rounded,
                          title: languageProvider.t('premium_player_looks'),
                          subtitle:
                              languageProvider.t('premium_player_looks_desc'),
                          isLocked: !hasPremiumAccess,
                          onTap: hasPremiumAccess
                              ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const PremiumAppearancePage(),
                                    ),
                                  )
                              : () => PremiumOfferSheet.show(
                                    context,
                                    highlightedFeature:
                                        PremiumOfferFeature.appearance,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        _PremiumSettingsTile(
                          icon: Icons.style_rounded,
                          title: languageProvider.t('premium_saved_looks'),
                          subtitle:
                              languageProvider.t('premium_saved_looks_desc'),
                          isLocked: !hasPremiumAccess,
                          onTap: hasPremiumAccess
                              ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const PremiumAppearancePage(),
                                    ),
                                  )
                              : () => PremiumOfferSheet.show(
                                    context,
                                    highlightedFeature:
                                        PremiumOfferFeature.appearance,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        _PremiumSettingsTile(
                          icon: Icons.graphic_eq_rounded,
                          title: languageProvider.t('premium_audio_tools'),
                          subtitle:
                              languageProvider.t('premium_audio_tools_desc'),
                          isLocked: !hasPremiumAccess,
                          onTap: hasPremiumAccess
                              ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const PremiumAudioToolsPage(),
                                    ),
                                  )
                              : () => PremiumOfferSheet.show(
                                    context,
                                    highlightedFeature:
                                        PremiumOfferFeature.audio,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              if (isPremiumBillingSupported) ...[
                _buildSectionHeader(
                  context,
                  languageProvider.t('premium_subscription'),
                ),
                _buildSettingsCard(
                  context,
                  children: [
                    if (hasPremiumAccess)
                      ListTile(
                        leading: _buildLeadingIcon(
                          Theme.of(context).primaryColor,
                          const PremiumSparkles(size: 22),
                        ),
                        title: Text(
                          languageProvider.t('premium_active'),
                          style: const TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          languageProvider.t('premium_auto_renewal'),
                          style: TextStyle(
                            color: subTextColor,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    if (hasPremiumAccess)
                      ListTile(
                        leading: _buildLeadingIcon(
                          Colors.blueGrey,
                          const Icon(
                            Icons.manage_accounts_rounded,
                            size: 24,
                          ),
                        ),
                        title: Text(
                          languageProvider.t('premium_manage_subscription'),
                          style: const TextStyle(color: textColor),
                        ),
                        trailing: Icon(
                          Icons.open_in_new_rounded,
                          color: Colors.grey.shade600,
                          size: 18,
                        ),
                        onTap: () => context
                            .read<SongProvider>()
                            .managePremiumSubscription(),
                      ),
                    ListTile(
                      leading: _buildLeadingIcon(
                        Colors.blueGrey,
                        const Icon(Icons.restore_rounded, size: 24),
                      ),
                      title: Text(
                        languageProvider.t('premium_restore_purchases'),
                        style: const TextStyle(color: textColor),
                      ),
                      subtitle: isFirebaseUserSignedIn
                          ? null
                          : Text(
                              languageProvider.t('premium_account_required'),
                              style: TextStyle(
                                color: subTextColor,
                                fontSize: 12,
                              ),
                            ),
                      trailing: isPremiumRestoreInProgress
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Theme.of(context).primaryColor,
                              ),
                            )
                          : Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: Colors.grey.shade600,
                              size: 14,
                            ),
                      onTap: isPremiumRestoreInProgress
                          ? null
                          : () {
                              if (!isFirebaseUserSignedIn) {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const LoginPage(),
                                  ),
                                );
                              } else {
                                context
                                    .read<SongProvider>()
                                    .restorePremiumPurchases();
                              }
                            },
                    ),
                    if (premiumBillingIssue != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: Colors.orange.shade300,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                premiumBillingIssueMessage(
                                  languageProvider,
                                  premiumBillingIssue,
                                ),
                                style: TextStyle(
                                  color: Colors.orange.shade200,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],

              // 2. Müzik Ayarları
              _buildSectionHeader(context, languageProvider.t('music')),
              _buildSettingsCard(
                context,
                children: [
                  ListTile(
                    leading: _buildLeadingIcon(
                      Colors.orange,
                      CustomIcons.svgIcon(
                        CustomIcons.timerRounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    title: Text(
                      languageProvider.t('sleep_timer'),
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      isSleepTimerActive
                          ? 'Bitiş: ${_formatTime(sleepTimerEndTime!)}'
                          : languageProvider.t('off'),
                      style: TextStyle(color: subTextColor, fontSize: 12),
                    ),
                    trailing: Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.grey.shade600,
                      size: 14,
                    ),
                    onTap: () => _showSleepTimerFullScreen(context),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(
                      height: 1,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                  Consumer<SongProvider>(
                    builder: (context, provider, child) {
                      return SwitchListTile(
                        secondary: _buildLeadingIcon(
                          Colors.blueAccent,
                          const Icon(
                            Icons.data_usage_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        title: Text(
                          languageProvider.t('data_saver'),
                          style: const TextStyle(color: Colors.white),
                        ),
                        subtitle: Text(
                          languageProvider.t('data_saver_desc'),
                          style: TextStyle(color: subTextColor, fontSize: 12),
                        ),
                        value: provider.isLowDataMode,
                        activeColor: Theme.of(context).primaryColor,
                        onChanged: (bool value) {
                          provider.toggleLowDataMode(value);
                        },
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(
                      height: 1,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                  ListTile(
                    leading: _buildLeadingIcon(
                      Colors.purpleAccent,
                      const Icon(
                        Icons.equalizer_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    title: Text(
                      languageProvider.t('equalizer'),
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      languageProvider.t('equalizer_desc'),
                      style: TextStyle(color: subTextColor, fontSize: 12),
                    ),
                    trailing: Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.grey.shade600,
                      size: 14,
                    ),
                    onTap: () => _showEqualizerFullScreen(context),
                  ),
                ],
              ),

              // 3. Veri ve Depolama
              _buildSectionHeader(context, languageProvider.t('data_storage')),
              _buildSettingsCard(
                context,
                children: [
                  Consumer<SongProvider>(
                    builder: (context, provider, child) {
                      return SwitchListTile(
                        secondary: _buildLeadingIcon(
                          Colors.teal,
                          const Icon(
                            Icons.wifi_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        title: Text(
                          languageProvider.t('download_wifi_only'),
                          style: const TextStyle(color: Colors.white),
                        ),
                        value: provider.downloadWifiOnly,
                        activeColor: Theme.of(context).primaryColor,
                        onChanged: (bool value) {
                          provider.setDownloadWifiOnly(value);
                        },
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(
                      height: 1,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                  ListTile(
                    leading: _buildLeadingIcon(
                      Colors.indigoAccent,
                      const Icon(
                        Icons.hd_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    title: Text(
                      languageProvider.t('download_quality'),
                      style: TextStyle(color: textColor),
                    ),
                    subtitle: Text(
                      _getQualityText(downloadQuality, languageProvider),
                      style: TextStyle(color: subTextColor, fontSize: 12),
                    ),
                    trailing: Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.grey.shade600,
                      size: 14,
                    ),
                    onTap: () => _showDownloadQualityFullScreen(context),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(
                      height: 1,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                  ListTile(
                    leading: _buildLeadingIcon(
                      Colors.orange,
                      const Icon(
                        Icons.cleaning_services_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    title: Text(
                      languageProvider.t('clear_search_cache'),
                      style: TextStyle(color: textColor),
                    ),
                    subtitle: Text(
                      languageProvider.t('clear_search_cache_desc'),
                      style: TextStyle(color: subTextColor, fontSize: 12),
                    ),
                    trailing: Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.grey.shade600,
                      size: 14,
                    ),
                    onTap: () => _showClearApiCacheDialog(context),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(
                      height: 1,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                  ListTile(
                    leading: _buildLeadingIcon(
                      Colors.red,
                      CustomIcons.svgIcon(CustomIcons.delete,
                          color: Colors.white),
                    ),
                    title: Text(
                      languageProvider.t('clear_cache'),
                      style: TextStyle(color: textColor),
                    ),
                    subtitle: Text(
                      languageProvider.t('clear_cache_desc'),
                      style: TextStyle(color: subTextColor, fontSize: 12),
                    ),
                    trailing: Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.grey.shade600,
                      size: 14,
                    ),
                    onTap: () => _showClearCacheDialog(context),
                  ),
                ],
              ),

              // 4. Hesap Ayarları
              if (user != null) ...[
                _buildSectionHeader(
                  context,
                  languageProvider.currentLanguage == 'tr'
                      ? 'Hesap'
                      : 'Account',
                ),
                _buildSettingsCard(
                  context,
                  children: [
                    if (user.email != null &&
                        user.providerData
                            .any((info) => info.providerId == 'password')) ...[
                      ListTile(
                        leading: _buildLeadingIcon(
                          Colors.blueAccent,
                          const Icon(
                            Icons.lock_reset_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        title: Text(
                          languageProvider.t('change_password'),
                          style: const TextStyle(color: textColor),
                        ),
                        subtitle: Text(
                          languageProvider.t('change_password_desc'),
                          style: TextStyle(color: subTextColor, fontSize: 12),
                        ),
                        trailing: Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Colors.grey.shade600,
                          size: 14,
                        ),
                        onTap: () {
                          CustomBottomSheet.show(
                            context: context,
                            title: languageProvider.t('change_password'),
                            message: languageProvider.currentLanguage == 'tr'
                                ? 'Şifre sıfırlama bağlantısı e-posta adresinize (${user.email}) gönderilecektir. Onaylıyor musunuz?'
                                : 'A password reset link will be sent to your email address (${user.email}). Do you confirm?',
                            primaryButtonText:
                                languageProvider.currentLanguage == 'tr'
                                    ? 'Evet, Gönder'
                                    : 'Yes, Send',
                            primaryButtonColor: Colors.blueAccent,
                            secondaryButtonText: languageProvider.t('cancel'),
                            onPrimaryButtonTap: () async {
                              Navigator.pop(
                                  context); // Önce onay penceresini kapat
                              try {
                                await authProvider.resetPassword(user.email!);
                                if (context.mounted) {
                                  CustomSnackBar.showSuccess(
                                    context: context,
                                    message:
                                        languageProvider.t('reset_link_sent'),
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  CustomSnackBar.showError(
                                    context: context,
                                    message: e
                                        .toString()
                                        .replaceAll('Exception: ', ''),
                                  );
                                }
                              }
                            },
                          );
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Divider(
                          height: 1,
                          color: Colors.white.withOpacity(0.05),
                        ),
                      ),
                    ],
                    ListTile(
                      leading: _buildLeadingIcon(
                        Colors.redAccent,
                        const Icon(
                          Icons.person_remove_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      title: Text(
                        languageProvider.currentLanguage == 'tr'
                            ? 'Hesabı Sil'
                            : 'Delete Account',
                        style: const TextStyle(color: textColor),
                      ),
                      subtitle: Text(
                        languageProvider.currentLanguage == 'tr'
                            ? 'Hesabınızı ve tüm verilerinizi kalıcı olarak silin'
                            : 'Permanently delete your account and all data',
                        style: TextStyle(color: subTextColor, fontSize: 12),
                      ),
                      trailing: Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Colors.grey.shade600,
                        size: 14,
                      ),
                      onTap: () {
                        CustomBottomSheet.show(
                          context: context,
                          title: languageProvider.currentLanguage == 'tr'
                              ? 'Hesabı Sil'
                              : 'Delete Account',
                          message: languageProvider.currentLanguage == 'tr'
                              ? 'Hesabınızı ve tüm verilerinizi kalıcı olarak silmek istediğinize emin misiniz? Bu işlem geri alınamaz.'
                              : 'Are you sure you want to permanently delete your account and all data? This action cannot be undone.',
                          primaryButtonText:
                              languageProvider.currentLanguage == 'tr'
                                  ? 'Evet, Sil'
                                  : 'Yes, Delete',
                          primaryButtonColor: Colors.redAccent,
                          secondaryButtonText: languageProvider.t('cancel'),
                          onPrimaryButtonTap: () async {
                            Navigator.pop(context);
                            final Uri url = Uri.parse(
                                'https://oynmusic.duckdns.org/hesap_silme.html');
                            if (!await launchUrl(url,
                                mode: LaunchMode.externalApplication)) {
                              if (context.mounted) {
                                CustomSnackBar.showError(
                                  context: context,
                                  message:
                                      languageProvider.currentLanguage == 'tr'
                                          ? 'Bağlantı açılamadı'
                                          : 'Could not launch URL',
                                );
                              }
                            }
                          },
                        );
                      },
                    ),
                  ],
                ),
              ],

              // 5. Uygulama Hakkında
              _buildSectionHeader(context, languageProvider.t('app')),
              _buildSettingsCard(
                context,
                children: [
                  ListTile(
                    leading: _buildLeadingIcon(
                      Colors.black,
                      const BrandLogo(
                        width: 24,
                        height: 24,
                      ),
                    ),
                    title: Text(
                      languageProvider.t('app_version'),
                      style: const TextStyle(color: textColor),
                    ),
                    trailing: FutureBuilder<PackageInfo>(
                      future: _packageInfoFuture,
                      builder: (context, snapshot) {
                        final version =
                            snapshot.hasData ? snapshot.data!.version : '...';
                        return Text(
                          version,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: hasCurrentSong
          ? Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    const Color(0xFF121212).withOpacity(1.0),
                    const Color(0xFF121212).withOpacity(0.9),
                    const Color(0xFF121212).withOpacity(0.6),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 0.85, 1.0],
                ),
              ),
              child: SafeArea(
                bottom: true,
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () => PlayerPage.show(context),
                      child: const MiniPlayer(),
                    ),
                    const SizedBox(height: 2),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  void _showLanguageFullScreen(BuildContext context) {
    final provider = context.read<LanguageProvider>();
    String selectedLanguage = provider.currentLanguage;

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (pageContext, animation, secondaryAnimation) {
          return Scaffold(
            backgroundColor: Theme.of(pageContext).scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.isTabletOrLandscape(pageContext)
                        ? 600
                        : double.infinity,
                  ),
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      final primaryColor = Theme.of(context).primaryColor;

                      Widget buildLangOption(
                          String code, String name, String flag) {
                        final isSelected = selectedLanguage == code;
                        return GestureDetector(
                          onTap: () {
                            setState(() => selectedLanguage = code);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? primaryColor.withOpacity(0.2)
                                  : Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: isSelected
                                    ? primaryColor.withOpacity(0.5)
                                    : Colors.white.withOpacity(0.1),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? primaryColor.withOpacity(0.2)
                                        : Colors.white.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(flag,
                                      style: const TextStyle(fontSize: 20)),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    name,
                                    style: TextStyle(
                                      color: isSelected
                                          ? primaryColor
                                          : Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (isSelected)
                                  Icon(Icons.check_circle_rounded,
                                      color: primaryColor, size: 24),
                              ],
                            ),
                          ),
                        );
                      }

                      return Column(
                        children: [
                          Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    color: Colors.white, size: 32),
                                onPressed: () => Navigator.pop(pageContext),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Icon(Icons.language_rounded,
                              size: 64, color: primaryColor),
                          const SizedBox(height: 16),
                          Text(
                            provider.t('language_selection'),
                            style: TextStyle(
                              color: primaryColor,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 32),
                          Expanded(
                            child: ListView(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              physics: const BouncingScrollPhysics(),
                              children: [
                                buildLangOption('en', 'English', '🇬🇧'),
                                buildLangOption('tr', 'Türkçe', '🇹🇷'),
                                buildLangOption('fr', 'Français', '🇫🇷'),
                                buildLangOption('de', 'Deutsch', '🇩🇪'),
                                buildLangOption('es', 'Español', '🇪🇸'),
                                buildLangOption('ar', 'العربية', '🇸🇦'),
                                buildLangOption('pt', 'Português', '🇧🇷'),
                                buildLangOption('ja', '日本語', '🇯🇵'),
                                buildLangOption('ko', '한국어', '🇰🇷'),
                                buildLangOption('ru', 'Русский', '🇷🇺'),
                                const SizedBox(height: 40),
                                SizedBox(
                                  width: double.infinity,
                                  height: 55,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(24),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                          sigmaX: 10, sigmaY: 10),
                                      child: InkWell(
                                        onTap: () async {
                                          provider
                                              .setLanguage(selectedLanguage);
                                          pageContext
                                              .read<SongProvider>()
                                              .rescheduleAllNotifications();
                                          Navigator.pop(pageContext);
                                        },
                                        borderRadius: BorderRadius.circular(24),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color:
                                                primaryColor.withOpacity(0.2),
                                            borderRadius:
                                                BorderRadius.circular(24),
                                            border: Border.all(
                                              color:
                                                  primaryColor.withOpacity(0.5),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Center(
                                            child: Text(
                                              provider.t('save'),
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
              position: animation.drive(tween), child: child);
        },
      ),
    );
  }

  String _getQualityText(String quality, LanguageProvider langProvider) {
    switch (quality) {
      case 'low':
        return langProvider.t('quality_low');
      case 'medium':
        return langProvider.t('quality_medium');
      case 'high':
      default:
        return langProvider.t('quality_high');
    }
  }

  void _showDownloadQualityFullScreen(BuildContext context) {
    final provider = context.read<SongProvider>();
    final langProvider = context.read<LanguageProvider>();
    String selectedQuality = provider.downloadQuality;

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (pageContext, animation, secondaryAnimation) {
          return Scaffold(
            backgroundColor: Theme.of(pageContext).scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.isTabletOrLandscape(pageContext)
                        ? 600
                        : double.infinity,
                  ),
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      final primaryColor = Theme.of(context).primaryColor;

                      Widget buildQualityOption(String code, String title,
                          String subtitle, IconData icon) {
                        final isSelected = selectedQuality == code;
                        return GestureDetector(
                          onTap: () => setState(() => selectedQuality = code),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? primaryColor.withOpacity(0.2)
                                  : Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: isSelected
                                    ? primaryColor.withOpacity(0.5)
                                    : Colors.white.withOpacity(0.1),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(icon,
                                    color: isSelected
                                        ? primaryColor
                                        : Colors.white70,
                                    size: 32),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: TextStyle(
                                          color: isSelected
                                              ? primaryColor
                                              : Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        subtitle,
                                        style: TextStyle(
                                          color: Colors.grey.shade400,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Icon(Icons.check_circle_rounded,
                                      color: primaryColor, size: 24),
                              ],
                            ),
                          ),
                        );
                      }

                      return Column(
                        children: [
                          Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    color: Colors.white, size: 32),
                                onPressed: () => Navigator.pop(pageContext),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Icon(Icons.hd_rounded, size: 64, color: primaryColor),
                          const SizedBox(height: 16),
                          Text(
                            langProvider.t('download_quality'),
                            style: TextStyle(
                              color: primaryColor,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 24.0),
                            child: Text(
                              langProvider.currentLanguage == 'tr'
                                  ? "Bu ayar MP3 indirmelerinde ses kalitesini (Bitrate), MP4 video indirmelerinde ise görüntü çözünürlüğünü (1080p, 720p, 480p) belirler."
                                  : "This setting determines the audio quality (Bitrate) for MP3 downloads, and the video resolution (1080p, 720p, 480p) for MP4 downloads.",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 13,
                                  height: 1.4),
                            ),
                          ),
                          const SizedBox(height: 32),
                          Expanded(
                            child: ListView(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              physics: const BouncingScrollPhysics(),
                              children: [
                                buildQualityOption(
                                  'high',
                                  langProvider.currentLanguage == 'tr'
                                      ? 'Yüksek Kalite'
                                      : 'High Quality',
                                  '1080p / 320kbps',
                                  Icons.hd_rounded,
                                ),
                                buildQualityOption(
                                  'medium',
                                  langProvider.currentLanguage == 'tr'
                                      ? 'Orta Kalite'
                                      : 'Medium Quality',
                                  '720p / 192kbps',
                                  Icons.sd_rounded,
                                ),
                                buildQualityOption(
                                  'low',
                                  langProvider.currentLanguage == 'tr'
                                      ? 'Düşük Kalite'
                                      : 'Low Quality',
                                  '480p / 128kbps',
                                  Icons.data_saver_on_rounded,
                                ),
                                const SizedBox(height: 40),
                                SizedBox(
                                  width: double.infinity,
                                  height: 55,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(24),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                          sigmaX: 10, sigmaY: 10),
                                      child: InkWell(
                                        onTap: () async {
                                          provider.setDownloadQuality(
                                              selectedQuality);
                                          Navigator.pop(pageContext);
                                        },
                                        borderRadius: BorderRadius.circular(24),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color:
                                                primaryColor.withOpacity(0.2),
                                            borderRadius:
                                                BorderRadius.circular(24),
                                            border: Border.all(
                                              color:
                                                  primaryColor.withOpacity(0.5),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Center(
                                            child: Text(
                                              langProvider.t('save') ??
                                                  (langProvider
                                                              .currentLanguage ==
                                                          'tr'
                                                      ? 'Kaydet'
                                                      : 'Save'),
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
              position: animation.drive(tween), child: child);
        },
      ),
    );
  }

  Widget _buildLeadingIcon(Color color, Widget icon) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: IconTheme(
        data: const IconThemeData(color: Colors.white),
        child: icon,
      ),
    );
  }

  String _formatTime(DateTime time) {
    return "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}";
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 16),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).primaryColor,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildSettingsCard(
    BuildContext context, {
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade900.withOpacity(0.6),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildColorOption(BuildContext context, Color color) {
    final themeProvider = context.watch<ThemeProvider>();
    final isSelected = themeProvider.primaryColor.value == color.value;

    return GestureDetector(
      onTap: () => context.read<ThemeProvider>().setPrimaryColor(color),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        margin: const EdgeInsets.only(right: 16),
        width: isSelected ? 48 : 40,
        height: isSelected ? 48 : 40,
        padding: EdgeInsets.all(isSelected ? 3 : 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? color : Colors.transparent,
            width: 2,
          ),
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              if (isSelected)
                BoxShadow(
                  color: color.withOpacity(0.5),
                  blurRadius: 10,
                  spreadRadius: 1,
                  offset: const Offset(0, 2),
                ),
            ],
          ),
          child: isSelected
              ? Center(
                  child: Icon(
                    Icons.check_rounded,
                    color: color == Colors.white ? Colors.black : Colors.white,
                    size: 20,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  void _showClearCacheDialog(BuildContext context) async {
    final provider = context.read<SongProvider>();
    final langProvider = context.read<LanguageProvider>();
    final cacheSize = await provider.getCacheSize();

    if (!context.mounted) return;

    CustomBottomSheet.show(
      context: context,
      title: langProvider.t('are_you_sure'),
      message: '${langProvider.t('clear_cache_warning')} ($cacheSize)',
      primaryButtonText: langProvider.t('clear'),
      primaryButtonColor: Colors.red,
      secondaryButtonText: langProvider.t('cancel'),
      onPrimaryButtonTap: () async {
        Navigator.pop(context);
        try {
          await context.read<SongProvider>().clearCache();
          if (context.mounted) {
            CustomSnackBar.showSuccess(
              context: context,
              message: langProvider.t('cache_cleared'),
            );
          }
        } catch (e) {
          if (context.mounted) {
            CustomSnackBar.showError(
              context: context,
              message: langProvider.t('an_error_occurred'),
            );
          }
        }
      },
    );
  }

  void _showClearApiCacheDialog(BuildContext context) {
    final langProvider = context.read<LanguageProvider>();
    CustomBottomSheet.show(
      context: context,
      title: langProvider.t('clear_api_cache_title'),
      message: langProvider.t('clear_api_cache_warning'),
      primaryButtonText: langProvider.t('clear'),
      primaryButtonColor: Colors.orange,
      secondaryButtonText: langProvider.t('cancel'),
      onPrimaryButtonTap: () async {
        Navigator.pop(context);
        try {
          await context.read<SongProvider>().clearApiCache();
          if (context.mounted) {
            CustomSnackBar.showSuccess(
              context: context,
              message: langProvider.t('api_cache_cleared'),
            );
          }
        } catch (e) {
          if (context.mounted) {
            CustomSnackBar.showError(
              context: context,
              message: langProvider.t('an_error_occurred'),
            );
          }
        }
      },
    );
  }

  void _showSleepTimerFullScreen(BuildContext context) {
    final langProvider = context.read<LanguageProvider>();

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (pageContext, animation, secondaryAnimation) {
          return Scaffold(
            backgroundColor: Theme.of(pageContext).scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.isTabletOrLandscape(pageContext)
                        ? 600
                        : double.infinity,
                  ),
                  child: Consumer<SongProvider>(
                    builder: (context, provider, child) {
                      final primaryColor = Theme.of(context).primaryColor;
                      return Column(
                        children: [
                          Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    color: Colors.white, size: 32),
                                onPressed: () => Navigator.pop(pageContext),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Icon(Icons.timer_rounded,
                              size: 64, color: primaryColor),
                          const SizedBox(height: 16),
                          Text(
                            langProvider.t('sleep_timer'),
                            style: TextStyle(
                              color: primaryColor,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (provider.isSleepTimerActive &&
                              provider.sleepTimerEndTime != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              "Kapanış: ${provider.sleepTimerEndTime!.hour.toString().padLeft(2, '0')}:${provider.sleepTimerEndTime!.minute.toString().padLeft(2, '0')}",
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                          ],
                          const SizedBox(height: 32),
                          Expanded(
                            child: ListView(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              physics: const BouncingScrollPhysics(),
                              children: [
                                Wrap(
                                  spacing: 16,
                                  runSpacing: 16,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    _buildModernTimerOption(context, 15),
                                    _buildModernTimerOption(context, 30),
                                    _buildModernTimerOption(context, 45),
                                    _buildModernTimerOption(context, 60),
                                    _buildModernTimerOption(context, 90),
                                    _buildModernTimerOption(context, 120),
                                  ],
                                ),
                                const SizedBox(height: 40),
                                if (provider.isSleepTimerActive)
                                  SizedBox(
                                    width: double.infinity,
                                    height: 55,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(24),
                                      child: BackdropFilter(
                                        filter: ImageFilter.blur(
                                            sigmaX: 10, sigmaY: 10),
                                        child: InkWell(
                                          onTap: () {
                                            provider.cancelSleepTimer();
                                            Navigator.pop(pageContext);
                                            CustomSnackBar.showInfo(
                                              context: context,
                                              message: langProvider
                                                  .t('timer_canceled'),
                                            );
                                          },
                                          borderRadius:
                                              BorderRadius.circular(24),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: Colors.redAccent
                                                  .withOpacity(0.2),
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                              border: Border.all(
                                                color: Colors.redAccent
                                                    .withOpacity(0.5),
                                                width: 1.5,
                                              ),
                                            ),
                                            child: Center(
                                              child: Text(
                                                langProvider.t('cancel'),
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
              position: animation.drive(tween), child: child);
        },
      ),
    );
  }

  Widget _buildModernTimerOption(BuildContext context, int minutes) {
    final langProvider = context.read<LanguageProvider>();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          context.read<SongProvider>().setSleepTimer(minutes);
          Navigator.pop(context);
          CustomSnackBar.showInfo(
            context: context,
            message: langProvider
                .t('timer_set')
                .replaceAll('%s', minutes.toString()),
          );
        },
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: (MediaQuery.of(context).size.width - 80) / 3,
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: Column(
            children: [
              Text(
                "$minutes",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                langProvider.t('duration').substring(
                      0,
                      2,
                    ), // "Süre" kelimesinin ilk 2 harfi (Sü) veya çeviriye göre değişir
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEqualizerFullScreen(BuildContext context) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (pageContext, animation, secondaryAnimation) {
          return const _EqualizerFullScreen();
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
              position: animation.drive(tween), child: child);
        },
      ),
    );
  }
}

class _UpdateCheckButton extends StatefulWidget {
  const _UpdateCheckButton();

  @override
  State<_UpdateCheckButton> createState() => _UpdateCheckButtonState();
}

class _UpdateCheckButtonState extends State<_UpdateCheckButton> {
  late Future<bool> _updateCheckFuture;

  @override
  void initState() {
    super.initState();
    // Gelecekteki işlem sadece bir kere başlatılır (Ayarlar sayfası kaydırıldığında tekrar Firestore okunmasını engeller)
    _updateCheckFuture = _checkIfUpdateAvailable();
  }

  Future<bool> _checkIfUpdateAvailable() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version; // Örn: 1.0.0

      final doc = await FirebaseFirestore.instance
          .collection('app_settings')
          .doc('config')
          .get(
            const GetOptions(source: Source.server),
          ); // Önbelleği yoksayıp zorunlu olarak taze veriyi sunucudan çeker
      if (doc.exists && doc.data() != null) {
        final latestVersion = doc.data()!['latest_version'] as String?;
        debugPrint(
          "👉 Cihazdaki Sürüm: $currentVersion | Firebase'deki Sürüm: $latestVersion",
        );

        if (latestVersion != null && latestVersion.isNotEmpty) {
          // Versiyonları '.' bazında ayır ve numara olarak kıyasla
          final currentParts = currentVersion
              .split('.')
              .map((e) => int.tryParse(e) ?? 0)
              .toList();
          final latestParts = latestVersion
              .split('.')
              .map((e) => int.tryParse(e) ?? 0)
              .toList();

          for (int i = 0; i < latestParts.length; i++) {
            final c = i < currentParts.length ? currentParts[i] : 0;
            final l = latestParts[i];
            if (l > c)
              return true; // Firestore'daki versiyon cihazdakinden daha büyük
            if (l < c) return false;
          }
        }
      }
    } catch (e) {
      debugPrint("Güncelleme kontrol hatası: $e");
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _updateCheckFuture,
      builder: (context, snapshot) {
        bool hasUpdate = snapshot.data ?? false;

        // Güncelleme yoksa hiçbir şey çizmeden widget'ı daralt
        if (!hasUpdate) return const SizedBox.shrink();

        final languageProvider = context.watch<LanguageProvider>();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Divider(height: 1, color: Colors.white.withOpacity(0.05)),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.greenAccent.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.greenAccent.withOpacity(0.5),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.greenAccent.withOpacity(0.2),
                          blurRadius: 15,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () async {
                          const storeUrl =
                              'https://play.google.com/store/apps/details?id=com.ahmed.oyn_music';
                          final uri = Uri.parse(storeUrl);
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          } else {
                            if (context.mounted) {
                              CustomSnackBar.showError(
                                context: context,
                                message: "Mağaza linki açılamadı.",
                              );
                            }
                          }
                        },
                        borderRadius: BorderRadius.circular(24),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.system_update_rounded,
                                color: Colors.greenAccent,
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                languageProvider.currentLanguage == 'tr'
                                    ? 'Yeni Güncelleme Mevcut'
                                    : 'New Update Available',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EqualizerFullScreen extends StatefulWidget {
  const _EqualizerFullScreen();

  @override
  State<_EqualizerFullScreen> createState() => _EqualizerFullScreenState();
}

class _EqualizerFullScreenState extends State<_EqualizerFullScreen> {
  late bool _isEnabled;
  late List<double> _values;
  final List<String> _freqs = ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];

  @override
  void initState() {
    super.initState();
    final provider = context.read<SongProvider>();
    _isEnabled = provider.isEqualizerEnabled;
    _values = List.from(provider.equalizerValues);
  }

  void _saveToProvider() {
    context.read<SongProvider>().updateEqualizerSettings(_isEnabled, _values);
  }

  void _reset() {
    setState(() {
      _values = [0.0, 0.0, 0.0, 0.0, 0.0];
    });
    _saveToProvider();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;
    final langProvider = context.watch<LanguageProvider>();
    final isSupported = context.select<SongProvider, bool>(
        (provider) => provider.isAudioEffectsSupported);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.isTabletOrLandscape(context)
                  ? 650
                  : double.infinity,
            ),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white, size: 32),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Icon(Icons.equalizer_rounded, size: 64, color: primaryColor),
                const SizedBox(height: 16),
                Text(
                  langProvider.t('equalizer'),
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 32),
                if (!isSupported)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      langProvider.t('eq_android_only'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white.withOpacity(0.6)),
                    ),
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _isEnabled
                                ? langProvider.t('custom_setting')
                                : langProvider.t('off'),
                            style: TextStyle(
                              color: _isEnabled
                                  ? primaryColor
                                  : Colors.grey.shade500,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Switch(
                            value: _isEnabled,
                            activeColor: primaryColor,
                            onChanged: isSupported
                                ? (val) {
                                    setState(() => _isEnabled = val);
                                    _saveToProvider();
                                  }
                                : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        height: 300,
                        padding: const EdgeInsets.symmetric(
                            vertical: 24, horizontal: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(24),
                          border:
                              Border.all(color: Colors.white.withOpacity(0.1)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: List.generate(5, (index) {
                            return Column(
                              children: [
                                Text(
                                  _values[index] > 0
                                      ? "+${_values[index].toInt()}dB"
                                      : "${_values[index].toInt()}dB",
                                  style: TextStyle(
                                    color: _isEnabled
                                        ? Colors.white
                                        : Colors.grey.shade700,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Expanded(
                                  child: RotatedBox(
                                    quarterTurns: 3,
                                    child: SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                        trackHeight: 6,
                                        activeTrackColor: _isEnabled
                                            ? primaryColor
                                            : Colors.grey.shade800,
                                        inactiveTrackColor: _isEnabled
                                            ? Colors.white.withOpacity(0.08)
                                            : Colors.white.withOpacity(0.02),
                                        thumbColor: _isEnabled
                                            ? Colors.white
                                            : Colors.grey.shade600,
                                        overlayColor:
                                            primaryColor.withOpacity(0.2),
                                        trackShape:
                                            const RoundedRectSliderTrackShape(),
                                      ),
                                      child: Slider(
                                        value: _values[index],
                                        min: -15,
                                        max: 15,
                                        divisions: 30,
                                        onChanged: _isEnabled && isSupported
                                            ? (val) {
                                                setState(() {
                                                  _values[index] = val;
                                                });
                                              }
                                            : null,
                                        onChangeEnd: _isEnabled && isSupported
                                            ? (val) => _saveToProvider()
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  _freqs[index],
                                  style: TextStyle(
                                    color: _isEnabled
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade700,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),
                      const SizedBox(height: 40),
                      if (_isEnabled && isSupported)
                        SizedBox(
                          width: double.infinity,
                          height: 55,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                              child: InkWell(
                                onTap: _reset,
                                borderRadius: BorderRadius.circular(24),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: primaryColor.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: primaryColor.withOpacity(0.5),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      langProvider.t('reset'),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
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

class _PremiumThemePreview extends StatelessWidget {
  const _PremiumThemePreview({
    required this.name,
    required this.colors,
    required this.onTap,
    required this.isLocked,
  });

  final String name;
  final List<Color> colors;
  final VoidCallback onTap;
  final bool isLocked;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).primaryColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
          ),
          child: Stack(
            children: [
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (isLocked)
                Positioned(
                  top: 9,
                  right: 9,
                  child: Icon(
                    Icons.lock_rounded,
                    color: accent,
                    size: 17,
                  ),
                ),
              Positioned(
                left: 10,
                top: 18,
                child: const PremiumSparkles(size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PremiumSettingsTile extends StatelessWidget {
  const _PremiumSettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.isLocked,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool isLocked;

  static const _instagramGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF833AB4),
      Color(0xFFC13584),
      Color(0xFFE1306C),
      Color(0xFFF77737),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: _instagramGradient,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: Colors.white, size: 23),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          color: Colors.grey,
          fontSize: 12,
        ),
      ),
      trailing: isLocked
          ? Icon(
              Icons.lock_rounded,
              color: Theme.of(context).primaryColor,
              size: 18,
            )
          : null,
    );
  }
}
