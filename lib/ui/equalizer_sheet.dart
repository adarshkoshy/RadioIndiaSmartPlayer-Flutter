import 'package:flutter/material.dart';

import '../state/app_state.dart';

/// The equalizer + sound boost sheet (port of `Equalizer.kt`'s dialog):
/// enable switch, preset chips, per-band sliders with frequency/dB labels,
/// and the Sound boost section (bass / stereo width / loudness).
///
/// The equalizer bands and loudness drive the device's real audio-session
/// effects (android.media.audiofx via just_audio). Bass boost and stereo
/// width have no public Flutter/AndroidX equivalent, so those levels are
/// persisted with the exact same keys as the native app and re-apply if you
/// move back to it.
Future<void> showEqualizerSheet(BuildContext context, AppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _EqualizerSheet(state: state),
  );
}

class _EqualizerSheet extends StatelessWidget {
  const _EqualizerSheet({required this.state});

  final AppState state;

  static const _defaultBands = [
    (60000, '60 Hz'),
    (230000, '230 Hz'),
    (910000, '910 Hz'),
    (3600000, '3.6 kHz'),
    (13000000, '13 kHz'),
  ];

  /// Frequency label for a band centre. just_audio reports centres in Hz,
  /// but some Android builds surface the raw milliHz value — handle both.
  static String _freqLabel(double value) {
    final hz = value > 100000 ? value / 1000.0 : value;
    if (hz >= 1000) {
      return '${(hz / 1000).toStringAsFixed(hz >= 10000 ? 0 : 1)} kHz';
    }
    return '${hz.toStringAsFixed(0)} Hz';
  }

  (int, String) _bandAt(int index) {
    if (state.eqDeviceBandFrequencies.length == state.eqDeviceBandCount &&
        index < state.eqDeviceBandFrequencies.length) {
      return (
        state.eqDeviceBandFrequencies[index].round(),
        _freqLabel(state.eqDeviceBandFrequencies[index])
      );
    }
    return _defaultBands[index.clamp(0, _defaultBands.length - 1)];
  }

  int get _bandCount =>
      state.eqDeviceBandCount.clamp(1, _defaultBands.length * 2);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Equalizer', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Drives the device\'s real audio-session equalizer; levels '
              'persist and re-apply on the next start.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              title: const Text('Enable equalizer'),
              value: state.eqEnabled,
              onChanged: state.setEqualizerEnabled,
            ),
            const SizedBox(height: 8),
            Text('Presets', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var i = 0; i < AppState.eqPresetNames.length; i++)
                  ChoiceChip(
                    label: Text(AppState.eqPresetNames[i]),
                    selected: state.eqPresetIndex == i,
                    onSelected: (_) => state.setEqualizerPreset(i),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Custom bands', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            for (var i = 0; i < _bandCount; i++)
              _BandSlider(
                state: state,
                band: i,
                label: _bandAt(i).$2,
                level: state.eqBandLevels.length > i
                    ? state.eqBandLevels[i]
                    : 0,
              ),
            const Divider(height: 32),
            Text('Sound boost', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(
              'Each effect runs only while its slider is above zero; level 0 '
              'always means fully off.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
            _BoostSlider(
              title: 'Bass boost',
              value: state.bassBoostLevel,
              max: 100,
              format: (v) => '$v%',
              onChanged: state.setBassBoost,
            ),
            _BoostSlider(
              title: 'Stereo width',
              value: state.stereoWidthLevel,
              max: 100,
              format: (v) => '$v%',
              onChanged: state.setStereoWidth,
            ),
            _BoostSlider(
              title: 'Loudness boost',
              value: state.loudnessBoostLevel,
              max: 10000,
              format: (v) =>
                  '${(v / 1000).toStringAsFixed(1)} dB',
              onChanged: state.setLoudnessBoost,
            ),
          ],
        ),
      ),
    );
  }
}

class _BandSlider extends StatelessWidget {
  const _BandSlider({
    required this.state,
    required this.band,
    required this.label,
    required this.level,
  });

  final AppState state;
  final int band;
  final String label;
  final int level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            Text('${(level / 100).toStringAsFixed(1)} dB',
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: theme.colorScheme.outline)),
          ],
        ),
        Slider(
          value: level.clamp(-1500, 1500).toDouble(),
          min: -1500,
          max: 1500,
          divisions: 30,
          label: '${(level / 100).toStringAsFixed(1)} dB',
          onChanged: (v) => state.setEqualizerBand(band, v.round()),
        ),
      ],
    );
  }
}

class _BoostSlider extends StatelessWidget {
  const _BoostSlider({
    required this.title,
    required this.value,
    required this.max,
    required this.format,
    required this.onChanged,
  });

  final String title;
  final int value;
  final int max;
  final String Function(int) format;
  final Future<void> Function(int) onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: theme.textTheme.labelMedium),
            Text(format(value),
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: theme.colorScheme.outline)),
          ],
        ),
        Slider(
          value: value.clamp(0, max).toDouble(),
          min: 0,
          max: max.toDouble(),
          onChanged: (v) => onChanged(v.round()),
        ),
      ],
    );
  }
}
