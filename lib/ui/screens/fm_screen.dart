import 'package:flutter/material.dart';

import '../../state/app_state.dart';

/// The FM Radio tab (port of `FmRadioCapability.kt`): capability detection
/// and handoff only — Android has no universal public API for controlling FM
/// tuner hardware, so detected flags are hints, not tuning.
class FmScreen extends StatefulWidget {
  const FmScreen({super.key, required this.state});

  final AppState state;

  @override
  State<FmScreen> createState() => _FmScreenState();
}

class _FmScreenState extends State<FmScreen> {
  @override
  void initState() {
    super.initState();
    widget.state.refreshFmCapability();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cap = widget.state.fmCapability;
    final hint = cap.hardwareHintPresent;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('FM Radio', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'This app detects FM hardware hints and hands off to the system '
            'FM app when one exists. Android has no universal public API for '
            'tuning FM hardware from third-party apps.',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        hint ? Icons.check_circle : Icons.info_outline,
                        color: hint
                            ? Colors.green.shade700
                            : theme.colorScheme.outline,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          hint
                              ? 'FM hardware flags advertised'
                              : 'No FM hardware flags advertised',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                  if (cap.advertisedFeatures.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Android reports: ${cap.advertisedFeatures.join(', ')}',
                        style: theme.textTheme.bodySmall),
                  ],
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: cap.systemFmAppInstalled
                        ? widget.state.openSystemFmApp
                        : null,
                    icon: const Icon(Icons.open_in_new),
                    label: Text(
                      cap.systemFmAppInstalled
                          ? 'Open system FM app'
                          : 'System FM app not installed',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
