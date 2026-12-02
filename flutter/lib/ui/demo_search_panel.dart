import 'package:flutter/material.dart';

/// Offline demonstration only. Favorites are owned by the demo route and
/// are never written to account preferences, cloud storage or a provider.
class DemoSearchPanel extends StatefulWidget {
  const DemoSearchPanel({super.key, required this.titles, required this.favorites});
  final List<(String, String)> titles;
  final Set<String> favorites;

  @override
  State<DemoSearchPanel> createState() => _DemoSearchPanelState();
}

class _DemoSearchPanelState extends State<DemoSearchPanel> {
  String _query = '';
  bool _onlyFavorites = false;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.titles.where((item) =>
      ('${item.$1} ${item.$2}').toLowerCase().contains(_query.trim().toLowerCase()) &&
      (!_onlyFavorites || widget.favorites.contains(item.$1))).toList();
    return AlertDialog(
      title: const Text('Demo search & favorites'),
      content: SizedBox(
        width: 480,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Fictional titles only. Favorites disappear when you exit Demo Mode.'),
          TextField(
            decoration: const InputDecoration(labelText: 'Search demo titles'),
            onChanged: (value) => setState(() => _query = value),
          ),
          SwitchListTile(
            title: const Text('Favorites only'),
            value: _onlyFavorites,
            onChanged: (value) => setState(() => _onlyFavorites = value),
          ),
          Flexible(child: filtered.isEmpty
            ? const Center(child: Text('No matching titles'))
            : ListView.builder(shrinkWrap: true, itemCount: filtered.length,
                itemBuilder: (_, index) {
                  final item = filtered[index];
                  final saved = widget.favorites.contains(item.$1);
                  return ListTile(
                    title: Text(item.$1), subtitle: Text(item.$2),
                    trailing: IconButton(
                      tooltip: saved ? 'Remove favorite' : 'Add favorite',
                      icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
                      onPressed: () => setState(() {
                        if (saved) { widget.favorites.remove(item.$1); }
                        else { widget.favorites.add(item.$1); }
                      }),
                    ),
                  );
                })),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    );
  }
}
