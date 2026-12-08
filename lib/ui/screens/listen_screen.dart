import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../widgets.dart';

/// The Listen tab (port of `ui/ListenScreen.kt`): source switcher, hidden
/// extraction status, native station grid with search + one-tap play,
/// Continue-listening chip, Add-stream form.
class ListenScreen extends StatelessWidget {
  const ListenScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stations = state.webStations
        .where((s) => s.title
            .toLowerCase()
            .contains(state.catalogQuery.toLowerCase()))
        .toList();

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: const Text('Listen'),
            pinned: false,
            floating: true,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Two live radio directories in one native player.',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.outline),
                  ),
                  const SizedBox(height: 12),
                  _SourceSwitcher(state: state),
                  const SizedBox(height: 12),
                  _ResumeChip(state: state),
                  const SizedBox(height: 12),
                  _AddStreamCard(state: state),
                  const SizedBox(height: 8),
                  if (state.catalogLoading) ...[
                    const LinearProgressIndicator(minHeight: 3),
                    const SizedBox(height: 8),
                  ],
                  if (state.catalogStatus.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        state.catalogStatus,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.outline),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          state.catalogTitle.isEmpty
                              ? 'Now browsing ${state.activeSource.label}'
                              : state.catalogTitle,
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Reload directory',
                        onPressed: () => state.loadCatalog(state.catalogUrl),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (stations.isEmpty && !state.catalogLoading)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'Stations appear here once the directory loads.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.outline),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.82,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final station = stations[i];
                    return _StationCard(
                      station: station,
                      resolving:
                          state.resolvingStation?.pageUrl == station.pageUrl,
                      onTap: () => state.playWebStation(station),
                    );
                  },
                  childCount: stations.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SourceSwitcher extends StatelessWidget {
  const _SourceSwitcher({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Directory source', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final source in SourceRegistryShim.builtIns)
              ChoiceChip(
                label: Text(source.label),
                selected: source.id == state.activeSourceId,
                onSelected: (_) => state.switchSource(source.id),
              ),
          ],
        ),
      ],
    );
  }
}

/// Expose builtIns without importing catalog files everywhere.
class SourceRegistryShim {
  static const builtIns = _builtIns;
}

const _builtIns = <WebSource>[
  WebSource('radioindia', 'RadioIndia.in', 'https://www.radioindia.in',
      ['www.radioindia.in', 'radioindia.in']),
  WebSource('radiosindia', 'RadiosIndia.com', 'https://radiosindia.com',
      ['radiosindia.com', 'www.radiosindia.com']),
  WebSource('onlineradiofm', 'OnlineRadioFM.in',
      'https://onlineradiofm.in/stations',
      ['onlineradiofm.in', 'www.onlineradiofm.in']),
];

class _ResumeChip extends StatelessWidget {
  const _ResumeChip({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final station = state.resumeStation;
    if (station == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => state.playNativeStation(station),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.play_circle_fill,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Continue listening',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: theme.colorScheme.outline),
                    ),
                    Text(
                      station.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddStreamCard extends StatelessWidget {
  const _AddStreamCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AddStreamForm(state: state),
      ),
    );
  }
}

class AddStreamForm extends StatefulWidget {
  const AddStreamForm({super.key, required this.state});

  final AppState state;

  @override
  State<AddStreamForm> createState() => _AddStreamFormState();
}

class _AddStreamFormState extends State<AddStreamForm> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _url = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Add a stream',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 12),
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(
                labelText: 'Station name', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
                labelText: 'HTTPS stream URL', border: OutlineInputBorder()),
            validator: (v) {
              final uri = Uri.tryParse(v ?? '');
              if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
                return 'Use a complete HTTPS audio URL';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              if (_formKey.currentState?.validate() != true) return;
              await widget.state.addStream(
                title: _title.text,
                url: _url.text,
              );
              if (context.mounted) {
                _title.clear();
                _url.clear();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Stream added')),
                );
              }
            },
            child: const Text('Add & play'),
          ),
        ],
      ),
    );
  }
}

class _StationCard extends StatelessWidget {
  const _StationCard({required this.station, this.resolving = false, required this.onTap});

  final WebStation station;
  final bool resolving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StationArtwork(
                url: station.artworkUrl,
                title: station.title,
                size: double.infinity == 0 ? 64 : 64,
              ),
              const SizedBox(height: 8),
              Text(
                station.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              const Spacer(),
              if (resolving)
                const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(Icons.play_arrow, color: theme.colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}
