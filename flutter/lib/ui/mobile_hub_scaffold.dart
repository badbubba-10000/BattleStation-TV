import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/navigation_brand.dart';

class MobileHubScaffold extends StatelessWidget {
  const MobileHubScaffold({
    super.key,
    required this.items,
    required this.page,
    required this.onSelect,
    required this.child,
  });
  final List<(String, IconData)> items;
  final String page;
  final ValueChanged<String> onSelect;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final style = context.watch<LibraryModel>().prefs.bstvTheme.interface;
    const labels = {
      0: 'Home',
      3: 'Movies',
      4: 'Series',
      5: 'Downloads',
      7: 'Library',
      9: 'Settings',
    };
    final ordered = {...style.navigationOrder, 3, 4, 7, 5, 9}
        .where(
          (id) =>
              id != 0 &&
              labels.containsKey(id) &&
              !style.hiddenNavigation.contains(id),
        )
        .take(3);
    final names = ['Home', ...ordered.map((id) => labels[id]!)];
    final shortcuts = [
      for (final name in names) items.firstWhere((i) => i.$1 == name),
    ];
    return Scaffold(
      appBar: AppBar(title: const BstvNavigationBrand()),
      body: child,
      bottomNavigationBar: NavigationBar(
        key: const Key('mobile-hub-navigation'),
        selectedIndex: names.contains(page)
            ? names.indexOf(page)
            : shortcuts.length,
        onDestinationSelected: (i) async {
          if (i < shortcuts.length) {
            onSelect(shortcuts[i].$1);
            return;
          }
          final chosen = await showModalBottomSheet<String>(
            context: context,
            isScrollControlled: true,
            builder: (context) => SafeArea(
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: .65,
                maxChildSize: .9,
                minChildSize: .4,
                builder: (context, scroll) => ListView(
                  controller: scroll,
                  children: [
                    const ListTile(title: Text('More destinations')),
                    for (final item in items.where(
                      (i) => !names.contains(i.$1),
                    ))
                      ListTile(
                        leading: Icon(item.$2),
                        title: Text(item.$1),
                        selected: page == item.$1,
                        onTap: () => Navigator.pop(context, item.$1),
                      ),
                  ],
                ),
              ),
            ),
          );
          if (chosen != null) onSelect(chosen);
        },
        destinations: [
          for (final item in shortcuts)
            NavigationDestination(icon: Icon(item.$2), label: item.$1),
          const NavigationDestination(
            icon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}
