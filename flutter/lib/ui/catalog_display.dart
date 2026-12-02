// Local, device-specific catalog presentation; independent of Home presets.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/ui/artwork.dart';
import 'package:iptvmac/ui/entertainment_details.dart';
import 'package:iptvmac/ui/item_views.dart';
import 'package:iptvmac/ui/play.dart';
import 'package:iptvmac/ui/tv.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CatalogMode {
  auto('Auto Grid'), small('Small Posters'), medium('Medium Posters'),
  large('Large Posters'), extraLarge('Extra Large Posters'),
  landscape('Landscape Cards'), compact('Compact List'), detailed('Detailed List'),
  text('Text Only'), flow('Cover Flow'), shelves('Category Shelves'), custom('Custom Grid');
  const CatalogMode(this.label);
  final String label;
}

class CatalogDisplayConfig {
  const CatalogDisplayConfig({this.mode = CatalogMode.auto, this.width = 160,
    this.gap = 12, this.columns = 0});
  final CatalogMode mode;
  final int width, gap, columns;
  static const prefix = 'bstv.catalogDisplay.v1.';
  static String key(DeviceLayoutProfile device, ItemType type) => '$prefix${device.name}.${type.name}';
  static CatalogDisplayConfig read(SharedPreferences prefs, DeviceLayoutProfile device, ItemType type) {
    final parts = (prefs.getString(key(device, type)) ?? '').split('|');
    if (parts.length != 4) return const CatalogDisplayConfig();
    final mode = CatalogMode.values.where((m) => m.name == parts[0]).firstOrNull ?? CatalogMode.auto;
    return CatalogDisplayConfig(mode: mode,
      width: (int.tryParse(parts[1]) ?? 160).clamp(96, 320).toInt(),
      gap: (int.tryParse(parts[2]) ?? 12).clamp(4, 28).toInt(),
      columns: (int.tryParse(parts[3]) ?? 0).clamp(0, 16).toInt());
  }
  Future<bool> save(SharedPreferences prefs, DeviceLayoutProfile device, ItemType type) =>
    prefs.setString(key(device, type), '${mode.name}|$width|$gap|$columns');
  CatalogDisplayConfig withMode(CatalogMode value) => CatalogDisplayConfig(mode: value, width: width, gap: gap, columns: columns);
  int columnCount(double available, double target, double spacing) {
    final maximum = math.max(1, ((available + spacing) / (96 + spacing)).floor());
    final desired = mode == CatalogMode.custom && columns > 0 ? columns : math.max(1, ((available + spacing) / (target + spacing)).floor());
    return math.min(maximum, desired);
  }
}

CatalogDisplayConfig currentCatalogDisplay(BuildContext context, LibraryModel model, ItemType type) =>
  CatalogDisplayConfig.read(model.prefs.updateStorage,
    model.prefs.effectiveLayout(MediaQuery.sizeOf(context).shortestSide), type);

class CatalogDisplayMenu extends StatelessWidget {
  const CatalogDisplayMenu({super.key, required this.type, required this.onChanged});
  final ItemType type;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>();
    final device = model.prefs.effectiveLayout(MediaQuery.sizeOf(context).shortestSide);
    final config = CatalogDisplayConfig.read(model.prefs.updateStorage, device, type);
    return PopupMenuButton<CatalogMode>(
      key: const Key('streaming-display'),
      tooltip: 'Catalog display: ${config.mode.label}',
      initialValue: config.mode,
      itemBuilder: (_) => [for (final mode in CatalogMode.values)
        CheckedPopupMenuItem(value: mode, checked: mode == config.mode, child: Text(mode.label))],
      onSelected: (mode) async {
        var next = config.withMode(mode);
        if (mode == CatalogMode.custom) {
          final selected = await showDialog<CatalogDisplayConfig>(context: context,
            builder: (_) => _CustomGridDialog(config: next));
          if (selected == null || !context.mounted) return;
          next = selected;
        }
        final saved = await next.save(model.prefs.updateStorage, device, type);
        if (!context.mounted) return;
        if (saved) { onChanged(); }
        else { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save catalog layout.'))); }
      },
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.view_module_outlined),
          if (MediaQuery.sizeOf(context).width >= 850) ...[
            const SizedBox(width: 6), Text(config.mode.label, maxLines: 1),
          ],
          const Icon(Icons.arrow_drop_down),
        ])),
    );
  }
}

class _CustomGridDialog extends StatefulWidget {
  const _CustomGridDialog({required this.config});
  final CatalogDisplayConfig config;
  @override State<_CustomGridDialog> createState() => _CustomGridDialogState();
}
class _CustomGridDialogState extends State<_CustomGridDialog> {
  late int width = widget.config.width, gap = widget.config.gap, columns = widget.config.columns;
  Widget setting(String label, int value, int min, int max, ValueChanged<int> change) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$label: ${label == 'Columns' && value == 0 ? 'Automatic' : value}'),
      Row(children: [
        IconButton(tooltip: 'Decrease $label', onPressed: value > min ? () => change(value - 1) : null, icon: const Icon(Icons.remove)),
        Expanded(child: Slider(value: value.toDouble(), min: min.toDouble(), max: max.toDouble(), divisions: max-min, onChanged: (v) => change(v.round()))),
        IconButton(tooltip: 'Increase $label', onPressed: value < max ? () => change(value + 1) : null, icon: const Icon(Icons.add)),
      ]),
    ]);
  @override Widget build(BuildContext context) => AlertDialog(
    title: const Text('Custom Grid'), scrollable: true,
    content: SizedBox(width: 400, child: Column(mainAxisSize: MainAxisSize.min, children: [
      setting('Poster width', width, 96, 320, (v) => setState(() => width = v)),
      setting('Spacing', gap, 4, 28, (v) => setState(() => gap = v)),
      setting('Columns', columns, 0, 16, (v) => setState(() => columns = v)),
      const Text('Manual columns fit the available space. Poster width is used when columns are automatic.'),
    ])),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(context, CatalogDisplayConfig(mode: CatalogMode.custom, width: width, gap: gap, columns: columns)), child: const Text('Apply'))],
  );
}

/// Slivers use the already filtered catalog, never issue a new provider query.
List<Widget> catalogSlivers(BuildContext context, LibraryModel model, List<Item> items, CatalogDisplayConfig config) {
  final mode = config.mode;
  if (mode == CatalogMode.auto) return [PosterGridSliver(items: items, autofocus: true, entries: model.continueInfo)];
  if (mode == CatalogMode.compact || mode == CatalogMode.detailed || mode == CatalogMode.text) {
    return [SliverList.builder(itemCount: items.length, itemBuilder: (context, i) {
      final item = items[i];
      final detail = mode == CatalogMode.detailed;
      final row = ListTile(
        key: ValueKey('interface-list-${item.id}'), autofocus: isTelevision && i == 0,
        leading: mode == CatalogMode.text ? null : SizedBox(width: detail ? 54 : 36,
          child: EntertainmentPoster(item: item, child: PosterImage(name: item.name, url: artUri(item.icon), maxPixel: 120))),
        title: Text(item.name, maxLines: detail ? 3 : 2, overflow: TextOverflow.ellipsis),
        subtitle: detail ? Text([if (item.rating?.isNotEmpty == true) 'Rating: ${item.rating}', if (item.containerExt?.isNotEmpty == true) item.containerExt!.toUpperCase()].join(' · ')) : null,
        trailing: mode == CatalogMode.text ? null : PlaylistBadge(item: item),
        onTap: () => openItem(context, item));
      return isTelevision && i == 0 ? TvEntry(child: row) : row;
    })];
  }
  if (mode == CatalogMode.flow) return [SliverToBoxAdapter(child: _CatalogShelf(items: items, width: 220, autofocus: true, flow: true))];
  if (mode == CatalogMode.shelves) {
    final names = {for (final c in model.categories) '${c.accountId}|${c.remoteId}': c.name};
    final groups = <String, List<Item>>{};
    for (final item in items) {
      final key = '${item.accountId}|${item.categoryId ?? ''}';
      (groups[key] ??= []).add(item);
    }
    final keys = groups.keys.toList(growable: false);
    return [SliverList.builder(itemCount: keys.length, itemBuilder: (_, i) => Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), child: Text(names[keys[i]] ?? 'Other', style: Theme.of(context).textTheme.titleMedium)),
        _CatalogShelf(items: groups[keys[i]]!, width: 140, autofocus: i == 0),
      ]))];
  }
  final width = switch (mode) {
    CatalogMode.small => 100.0, CatalogMode.medium => 150.0,
    CatalogMode.large => 210.0, CatalogMode.extraLarge => 290.0,
    CatalogMode.landscape => 240.0, _ => config.width.toDouble(),
  };
  final aspect = mode == CatalogMode.landscape ? 16 / 9 : 2 / 3;
  final gap = mode == CatalogMode.custom ? config.gap.toDouble() : 12.0;
  return [SliverPadding(padding: const EdgeInsets.all(12), sliver: SliverLayoutBuilder(builder: (context, constraints) {
    final cols = config.columnCount(constraints.crossAxisExtent, width, gap);
    final cell = math.max(1.0, (constraints.crossAxisExtent - gap * (cols - 1)) / cols);
    return SliverGrid.builder(itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols,
        crossAxisSpacing: gap, mainAxisSpacing: gap, mainAxisExtent: cell / aspect + textHeight(context, 3) + 12),
      itemBuilder: (_, i) => PosterCell(key: ValueKey(items[i].id), item: items[i], artworkAspect: aspect,
        autofocus: i == 0, entry: model.continueInfo[items[i].id]));
  }))];
}

class _CatalogShelf extends StatelessWidget {
  const _CatalogShelf({required this.items, required this.width, this.autofocus = false, this.flow = false});
  final List<Item> items;
  final double width;
  final bool autofocus, flow;
  @override Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final w = math.min(width, math.max(96.0, constraints.maxWidth - 32));
    return SizedBox(height: w * 1.5 + textHeight(context, 2) + 24,
      child: ListView.builder(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(8),
        scrollCacheExtent: tvCache(1200), itemCount: items.length, itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6), child: SizedBox(width: w,
            child: flow ? _FlowFocus(child: PosterCell(item: items[i], autofocus: autofocus && i == 0)) : PosterCell(item: items[i], autofocus: autofocus && i == 0)))));
  });
}
class _FlowFocus extends StatefulWidget {
  const _FlowFocus({required this.child});
  final Widget child;
  @override State<_FlowFocus> createState() => _FlowFocusState();
}
class _FlowFocusState extends State<_FlowFocus> {
  bool focused = false;
  @override Widget build(BuildContext context) => Focus(canRequestFocus: false, skipTraversal: true,
    onFocusChange: (value) => setState(() => focused = value),
    child: AnimatedContainer(duration: const Duration(milliseconds: 120), padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(width: 2,
        color: focused ? Theme.of(context).colorScheme.primary : Colors.transparent)), child: widget.child));
}
