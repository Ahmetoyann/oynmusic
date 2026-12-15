import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:muzik_app/providers/language_provider.dart';
import 'package:muzik_app/providers/song_provider.dart';
import 'package:muzik_app/widgets/custom_app_bar.dart';
import 'package:muzik_app/widgets/custom_snack_bar.dart';
import 'package:muzik_app/widgets/premium_name_entry_sheet.dart';

class PremiumAudioToolsPage extends StatelessWidget {
  const PremiumAudioToolsPage({super.key});

  static const _presets = <String, List<double>>{
    'flat': [0, 0, 0, 0, 0],
    'bass': [5, 4, 1, -1, 0],
    'vocal': [-2, 1, 3, 3, 1],
    'acoustic': [2, 1, 0, 2, 3],
  };
  static const bandNames = ['60 Hz', '230 Hz', '910 Hz', '3.6 kHz', '14 kHz'];

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageProvider>();
    final provider = context.read<SongProvider>();
    final isCrossfadeEnabled = context.select<SongProvider, bool>(
      (state) => state.isPremiumCrossfadeEnabled,
    );
    final crossfadeSeconds = context.select<SongProvider, int>(
      (state) => state.premiumCrossfadeDurationSeconds,
    );
    final isNormalizationEnabled = context.select<SongProvider, bool>(
      (state) => state.isLoudnessNormalizationEnabled,
    );
    final normalizationGain = context.select<SongProvider, double>(
      (state) => state.loudnessTargetGainDb,
    );
    final isEqualizerEnabled = context.select<SongProvider, bool>(
      (state) => state.isEqualizerEnabled,
    );
    final values = context.select<SongProvider, List<double>>(
      (state) => state.equalizerValues,
    );
    final activeProfile = context.select<SongProvider, String>(
      (state) => state.activePremiumEqualizerProfile,
    );
    context.select<SongProvider, String>(
      (state) => state.savedPremiumEqualizerProfiles.keys.join('|'),
    );
    final savedProfiles = provider.savedPremiumEqualizerProfiles;
    final color = Theme.of(context).primaryColor;
    final isSupported = provider.isAudioEffectsSupported;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: language.t('premium_audio_title'),
        centerTitle: true,
        showLeading: true,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 36),
              children: [
                _AudioHero(
                    color: color, subtitle: language.t('premium_audio_intro')),
                const SizedBox(height: 18),
                _CrossfadeCard(
                  color: color,
                  enabled: isCrossfadeEnabled,
                  seconds: crossfadeSeconds,
                  onEnabledChanged: provider.setPremiumCrossfadeEnabled,
                  onSecondsChanged: provider.setPremiumCrossfadeDuration,
                  language: language,
                ),
                const SizedBox(height: 12),
                if (!isSupported)
                  _PlatformNotice(
                    color: color,
                    text: language.t('premium_android_audio_notice'),
                  )
                else ...[
                  _NormalizationCard(
                    color: color,
                    enabled: isNormalizationEnabled,
                    gain: normalizationGain,
                    onEnabledChanged: provider.setLoudnessNormalizationEnabled,
                    onGainChanged: provider.setLoudnessTargetGain,
                    language: language,
                  ),
                  const SizedBox(height: 12),
                  _EqualizerCard(
                    color: color,
                    enabled: isEqualizerEnabled,
                    values: values,
                    activeProfile: activeProfile,
                    savedProfiles: savedProfiles,
                    onEnabledChanged: (enabled) =>
                        provider.updateEqualizerSettings(enabled, values),
                    onValuesChanged: (index, value) {
                      final updated = List<double>.from(values);
                      updated[index] = value;
                      provider.updateEqualizerSettings(true, updated);
                    },
                    onApplyPreset: (id) => provider
                        .applyPremiumEqualizerProfile(id, _presets[id]!),
                    onApplySavedProfile: (name) =>
                        provider.applyPremiumEqualizerProfile(
                      name,
                      provider.savedPremiumEqualizerProfiles[name]!,
                    ),
                    onSaveProfile: (name) =>
                        provider.savePremiumEqualizerProfile(name),
                    onDeleteProfile: provider.deletePremiumEqualizerProfile,
                    language: language,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AudioHero extends StatelessWidget {
  const _AudioHero({required this.color, required this.subtitle});

  final Color color;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.28), const Color(0xFF17131F)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(Icons.graphic_eq_rounded, color: color, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              subtitle,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                height: 1.4,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CrossfadeCard extends StatefulWidget {
  const _CrossfadeCard({
    required this.color,
    required this.enabled,
    required this.seconds,
    required this.onEnabledChanged,
    required this.onSecondsChanged,
    required this.language,
  });

  final Color color;
  final bool enabled;
  final int seconds;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<int> onSecondsChanged;
  final LanguageProvider language;

  @override
  State<_CrossfadeCard> createState() => _CrossfadeCardState();
}

class _CrossfadeCardState extends State<_CrossfadeCard> {
  late double _seconds;

  @override
  void initState() {
    super.initState();
    _seconds = widget.seconds.toDouble();
  }

  @override
  void didUpdateWidget(covariant _CrossfadeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seconds != widget.seconds) {
      _seconds = widget.seconds.toDouble();
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ToolCard(
      color: widget.color,
      icon: Icons.multitrack_audio_rounded,
      title: widget.language.t('premium_crossfade'),
      subtitle: widget.language.t('premium_crossfade_desc'),
      enabled: widget.enabled,
      onEnabledChanged: widget.onEnabledChanged,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.language.t('premium_crossfade_duration'),
                style: TextStyle(color: Colors.white.withValues(alpha: 0.68)),
              ),
              Text(
                '${_seconds.round()} ${widget.language.t('seconds_short')}',
                style: TextStyle(
                  color: widget.color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          Slider(
            value: _seconds,
            min: 2,
            max: 12,
            divisions: 10,
            activeColor: widget.color,
            onChanged: widget.enabled
                ? (value) => setState(() => _seconds = value)
                : null,
            onChangeEnd: widget.enabled
                ? (value) => widget.onSecondsChanged(value.round())
                : null,
          ),
        ],
      ),
    );
  }
}

class _NormalizationCard extends StatefulWidget {
  const _NormalizationCard({
    required this.color,
    required this.enabled,
    required this.gain,
    required this.onEnabledChanged,
    required this.onGainChanged,
    required this.language,
  });

  final Color color;
  final bool enabled;
  final double gain;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<double> onGainChanged;
  final LanguageProvider language;

  @override
  State<_NormalizationCard> createState() => _NormalizationCardState();
}

class _NormalizationCardState extends State<_NormalizationCard> {
  late double _gain;

  @override
  void initState() {
    super.initState();
    _gain = widget.gain;
  }

  @override
  void didUpdateWidget(covariant _NormalizationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gain != widget.gain) {
      _gain = widget.gain;
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ToolCard(
      color: widget.color,
      icon: Icons.equalizer_rounded,
      title: widget.language.t('premium_normalization'),
      subtitle: widget.language.t('premium_normalization_desc'),
      enabled: widget.enabled,
      onEnabledChanged: widget.onEnabledChanged,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.language.t('premium_normalization_strength'),
                style: TextStyle(color: Colors.white.withValues(alpha: 0.68)),
              ),
              Text(
                '+${_gain.toStringAsFixed(1)} dB',
                style: TextStyle(
                  color: widget.color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          Slider(
            value: _gain,
            min: 0,
            max: 6,
            divisions: 12,
            activeColor: widget.color,
            onChanged: widget.enabled
                ? (value) => setState(() => _gain = value)
                : null,
            onChangeEnd: widget.enabled ? widget.onGainChanged : null,
          ),
        ],
      ),
    );
  }
}

class _EqualizerCard extends StatelessWidget {
  const _EqualizerCard({
    required this.color,
    required this.enabled,
    required this.values,
    required this.activeProfile,
    required this.savedProfiles,
    required this.onEnabledChanged,
    required this.onValuesChanged,
    required this.onApplyPreset,
    required this.onApplySavedProfile,
    required this.onSaveProfile,
    required this.onDeleteProfile,
    required this.language,
  });

  final Color color;
  final bool enabled;
  final List<double> values;
  final String activeProfile;
  final Map<String, List<double>> savedProfiles;
  final ValueChanged<bool> onEnabledChanged;
  final void Function(int index, double value) onValuesChanged;
  final void Function(String id) onApplyPreset;
  final void Function(String name) onApplySavedProfile;
  final Future<void> Function(String name) onSaveProfile;
  final Future<void> Function(String name) onDeleteProfile;
  final LanguageProvider language;

  @override
  Widget build(BuildContext context) {
    return _ToolCard(
      color: color,
      icon: Icons.tune_rounded,
      title: language.t('premium_equalizer'),
      subtitle: language.t('premium_equalizer_desc'),
      enabled: enabled,
      onEnabledChanged: onEnabledChanged,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            language.t('premium_equalizer_presets'),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in const ['flat', 'bass', 'vocal', 'acoustic'])
                _PresetChip(
                  label: language.t('premium_eq_$id'),
                  selected: activeProfile == id,
                  color: color,
                  onTap: () => onApplyPreset(id),
                ),
              for (final name in savedProfiles.keys)
                _PresetChip(
                  label: name,
                  selected: activeProfile == name,
                  color: color,
                  onTap: () => onApplySavedProfile(name),
                  onLongPress: () => onDeleteProfile(name),
                ),
            ],
          ),
          const SizedBox(height: 20),
          for (var index = 0; index < values.length && index < 5; index++)
            _EqualizerBandSlider(
              label: PremiumAudioToolsPage.bandNames[index],
              value: values[index],
              color: color,
              enabled: enabled,
              onChanged: (value) => onValuesChanged(index, value),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: enabled ? () => _promptProfileName(context) : null,
            icon: const Icon(Icons.bookmark_add_outlined),
            label: Text(language.t('premium_save_eq_profile')),
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color.withValues(alpha: 0.6)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          if (savedProfiles.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                language.t('premium_delete_eq_hint'),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.42),
                  fontSize: 11,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _promptProfileName(BuildContext context) async {
    final name = await PremiumNameEntrySheet.show(
      context: context,
      title: language.t('premium_save_eq_profile'),
      nameLabel: language.t('premium_eq_profile_name'),
      cancelLabel: language.t('cancel'),
      saveLabel: language.t('save'),
      accentColor: color,
      icon: Icons.tune_rounded,
    );

    if (name == null || !context.mounted) return;
    try {
      await onSaveProfile(name);
    } catch (error, stackTrace) {
      debugPrint('Equalizer profile could not be saved: $error\n$stackTrace');
      if (context.mounted) {
        CustomSnackBar.showError(
          context: context,
          message: error.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }
}

class _EqualizerBandSlider extends StatefulWidget {
  const _EqualizerBandSlider({
    required this.label,
    required this.value,
    required this.color,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final double value;
  final Color color;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  State<_EqualizerBandSlider> createState() => _EqualizerBandSliderState();
}

class _EqualizerBandSliderState extends State<_EqualizerBandSlider> {
  late double _value;

  @override
  void initState() {
    super.initState();
    _value = widget.value.clamp(-12, 12).toDouble();
  }

  @override
  void didUpdateWidget(covariant _EqualizerBandSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = widget.value.clamp(-12, 12).toDouble();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 58,
          child: Text(
            widget.label,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.62), fontSize: 11),
          ),
        ),
        Expanded(
          child: Slider(
            value: _value,
            min: -12,
            max: 12,
            divisions: 48,
            activeColor: widget.color,
            onChanged: widget.enabled
                ? (value) => setState(() => _value = value)
                : null,
            onChangeEnd: widget.enabled ? widget.onChanged : null,
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            '${_value >= 0 ? '+' : ''}${_value.toStringAsFixed(1)}',
            textAlign: TextAlign.end,
            style: TextStyle(color: widget.color, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color.withValues(alpha: 0.8) : Colors.white12,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? color : Colors.white70,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.onEnabledChanged,
    required this.child,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final ValueChanged<bool> onEnabledChanged;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF17171D),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: color),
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
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        height: 1.3,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: enabled,
                activeThumbColor: color,
                onChanged: onEnabledChanged,
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _PlatformNotice extends StatelessWidget {
  const _PlatformNotice({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.74),
                height: 1.4,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
