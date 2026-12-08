import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';

/// The Regions tab (port of `RegionsAndFavoritesScreens.kt`): state list;
/// tapping one loads that region's station grid through the hidden extractor.
class RegionsScreen extends StatelessWidget {
  const RegionsScreen({super.key, required this.state});

  final AppState state;

  static const regions = [
    ('All India', '/', 'Hindi English'),
    ('Kerala', '/radio/kerala', 'Malayalam'),
    ('Tamil Nadu', '/radio/tamil-nadu', 'Tamil'),
    ('Karnataka', '/radio/karnataka', 'Kannada'),
    ('Andhra Pradesh', '/radio/andhra-pradesh', 'Telugu'),
    ('Telangana', '/radio/telangana', 'Telugu Urdu'),
    ('Maharashtra', '/radio/maharashtra', 'Marathi Hindi'),
    ('Goa', '/radio/goa', 'Konkani Marathi'),
    ('Gujarat', '/radio/gujarat', 'Gujarati'),
    ('Punjab', '/radio/punjab', 'Punjabi'),
    ('West Bengal', '/radio/west-bengal', 'Bengali'),
    ('Uttar Pradesh', '/radio/uttar-pradesh', 'Hindi Urdu'),
    ('Rajasthan', '/radio/rajasthan', 'Rajasthani Hindi'),
    ('Assam', '/radio/assam', 'Assamese'),
    ('Odisha', '/radio/odisha', 'Odia'),
    ('Bihar', '/radio/bihar', 'Bhojpuri Hindi'),
    ('Haryana', '/radio/haryana', 'Haryanvi Hindi'),
    ('Himachal Pradesh', '/radio/himachal-pradesh', 'Hindi'),
    ('Jharkhand', '/radio/jharkhand', 'Hindi'),
    ('Madhya Pradesh', '/radio/madhya-pradesh', 'Hindi'),
    ('Uttarakhand', '/radio/uttarakhand', 'Hindi'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: const Text('Regions')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  final (name, path, languages) = regions[i];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: theme.colorScheme.primaryContainer,
                        child: Icon(Icons.location_on,
                            color: theme.colorScheme.onPrimaryContainer),
                      ),
                      title: Text(name),
                      subtitle: Text(languages),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        state.switchTab(AppTab.listen);
                        state.loadCatalog(
                            '${state.activeSource.home}$path');
                      },
                    ),
                  );
                },
                childCount: regions.length,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
