import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:muzik_app/providers/language_provider.dart';
import 'package:muzik_app/providers/theme_provider.dart';
import 'package:muzik_app/widgets/custom_app_bar.dart';
import 'package:muzik_app/widgets/custom_snack_bar.dart';
import 'package:muzik_app/widgets/premium_name_entry_sheet.dart';
import 'package:muzik_app/widgets/premium_sparkles.dart';

class PremiumAppearancePage extends StatelessWidget {
  const PremiumAppearancePage({super.key});

  static const _themes = [
    ('midnight', Color(0xFF090B1A), Color(0xFF635BFF)),
    ('ocean', Color(0xFF062C3A), Color(0xFF00B8D9)),
    ('aurora', Color(0xFF26113D), Color(0xFFFF5DA2)),
  ];

  static const _looks = [
    ('immersive', Icons.crop_square_rounded),
    ('glass', Icons.blur_on_rounded),
    ('vinyl', Icons.album_rounded),
    ('aurora', Icons.auto_awesome_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final language = context.watch<LanguageProvider>();
    final profiles = theme.savedAppearanceProfiles;
    final primaryColor = theme.primaryColor;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: language.t('premium_appearance_title'),
        centerTitle: true,
        showLeading: true,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
              children: [
                _SectionHeading(
                  icon: Icons.palette_rounded,
                  title: language.t('premium_theme_packs'),
                  subtitle: language.t('premium_theme_packs_desc'),
                  color: primaryColor,
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 118,
                  child: Row(
                    children: [
                      for (var index = 0; index < _themes.length; index++) ...[
                        if (index > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _ThemePackCard(
                            id: _themes[index].$1,
                            background: _themes[index].$2,
                            accent: _themes[index].$3,
                            selected:
                                theme.premiumThemePreset == _themes[index].$1,
                            onTap: () => theme
                                .applyPremiumThemePreset(_themes[index].$1),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                _SectionHeading(
                  icon: Icons.album_rounded,
                  title: language.t('premium_player_looks'),
                  subtitle: language.t('premium_player_looks_desc'),
                  color: primaryColor,
                ),
                const SizedBox(height: 14),
                for (final look in _looks) ...[
                  _PlayerLookTile(
                    id: look.$1,
                    icon: look.$2,
                    title: language.t('premium_look_${look.$1}'),
                    description: language.t('premium_look_${look.$1}_desc'),
                    selected: theme.playerAppearance == look.$1,
                    color: primaryColor,
                    onTap: () => theme.setPlayerAppearance(look.$1),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 24),
                _SectionHeading(
                  icon: Icons.bookmarks_rounded,
                  title: language.t('premium_saved_looks'),
                  subtitle: language.t('premium_saved_looks_desc'),
                  color: primaryColor,
                ),
                const SizedBox(height: 14),
                _SaveLookButton(
                  color: primaryColor,
                  label: language.t('premium_save_current_look'),
                  onPressed: () =>
                      _saveProfile(context, language, primaryColor),
                ),
                if (profiles.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Center(
                      child: Text(
                        language.t('premium_no_saved_looks'),
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55)),
                      ),
                    ),
                  )
                else ...[
                  const SizedBox(height: 12),
                  for (final profile in profiles)
                    _SavedLookTile(
                      profile: profile,
                      color: primaryColor,
                      onApply: () =>
                          theme.applyAppearanceProfile(profile['name'] ?? ''),
                      onDelete: () =>
                          theme.deleteAppearanceProfile(profile['name'] ?? ''),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveProfile(
    BuildContext context,
    LanguageProvider language,
    Color accentColor,
  ) async {
    final name = await PremiumNameEntrySheet.show(
      context: context,
      title: language.t('premium_save_current_look'),
      nameLabel: language.t('premium_eq_profile_name'),
      cancelLabel: language.t('cancel'),
      saveLabel: language.t('save'),
      accentColor: accentColor,
      icon: Icons.bookmarks_rounded,
    );

    if (name == null || !context.mounted) return;
    try {
      await context.read<ThemeProvider>().saveAppearanceProfile(name);
    } catch (error, stackTrace) {
      debugPrint('Appearance profile could not be saved: $error\n$stackTrace');
      if (context.mounted) {
        CustomSnackBar.showError(
          context: context,
          message: error.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemePackCard extends StatelessWidget {
  const _ThemePackCard({
    required this.id,
    required this.background,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String id;
  final Color background;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageProvider>();
    final title = language.t('premium_theme_$id');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [background, accent.withValues(alpha: 0.85)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.16),
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -14,
                top: -20,
                child: Opacity(
                  opacity: 0.08,
                  child: const PremiumSparkles(size: 78),
                ),
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (selected)
                const Positioned(
                  top: 9,
                  right: 9,
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerLookTile extends StatelessWidget {
  const _PlayerLookTile({
    required this.id,
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String id;
  final IconData icon;
  final String title;
  final String description;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? color.withValues(alpha: 0.12)
          : Colors.white.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.65) : Colors.white12,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      color.withValues(alpha: 0.9),
                      const Color(0xFF633BCE)
                    ],
                  ),
                  borderRadius: BorderRadius.circular(
                    id == 'vinyl' ? 24 : 14,
                  ),
                ),
                child: id == 'aurora'
                    ? const PremiumSparkles(size: 22)
                    : Icon(icon, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? color : Colors.white38,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveLookButton extends StatelessWidget {
  const _SaveLookButton({
    required this.color,
    required this.label,
    required this.onPressed,
  });

  final Color color;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.add_rounded),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor:
              color.computeLuminance() > 0.5 ? Colors.black : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

class _SavedLookTile extends StatelessWidget {
  const _SavedLookTile({
    required this.profile,
    required this.color,
    required this.onApply,
    required this.onDelete,
  });

  final Map<String, String> profile;
  final Color color;
  final VoidCallback onApply;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageProvider>();
    final themeName = profile['theme'] ?? 'custom';
    final appearanceName = profile['playerAppearance'] ?? 'immersive';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: ListTile(
        leading: Icon(Icons.bookmark_rounded, color: color),
        title: Text(
          profile['name'] ?? '',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          '${language.t('premium_theme_$themeName')} · ${language.t('premium_look_$appearanceName')}',
          style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: language.t('apply'),
              onPressed: onApply,
              icon: Icon(Icons.check_rounded, color: color),
            ),
            IconButton(
              tooltip: language.t('delete'),
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded,
                  color: Colors.white54),
            ),
          ],
        ),
      ),
    );
  }
}
