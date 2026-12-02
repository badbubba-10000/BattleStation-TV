import 'entertainment_details.dart';

import 'package:flutter/material.dart';
import 'package:iptvmac/bstv/interface_colors.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/ui/artwork.dart';
import 'package:iptvmac/ui/play.dart';

/// Uses only already-imported/cached metadata; changing presentation never fetches
/// provider metadata or starts playback. Carousel selection is explicit.
class CinematicHero extends StatefulWidget {
  const CinematicHero({
    super.key,
    required this.items,
    this.minHeight = 0,
    this.backgroundOverride,
  });
  final double minHeight;
  final Color? backgroundOverride;
  final List<Item> items;
  @override
  State<CinematicHero> createState() => _CinematicHeroState();
}

class _CinematicHeroState extends State<CinematicHero> {
  int selected = 0;
  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final model = context.watch<LibraryModel>();
    final mode = model.prefs.bstvTheme.interface.heroPresentation;
    final index = selected.clamp(0, widget.items.length - 1);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, c) {
          final dual =
              mode == 'dual' && c.maxWidth >= 680 && widget.items.length > 1;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dual)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _HeroTile(
                        item: widget.items[0],
                        minHeight: widget.minHeight,
                        backgroundOverride: widget.backgroundOverride,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _HeroTile(
                        item: widget.items[1],
                        minHeight: widget.minHeight,
                        backgroundOverride: widget.backgroundOverride,
                      ),
                    ),
                  ],
                )
              else
                _HeroTile(
                  item: widget.items[index],
                  minHeight: widget.minHeight,
                  backgroundOverride: widget.backgroundOverride,
                ),
              if (mode == 'carousel')
                Wrap(
                  spacing: 4,
                  children: [
                    for (var i = 0; i < widget.items.length; i++)
                      IconButton(
                        tooltip: 'Featured ${i + 1}',
                        onPressed: () => setState(() => selected = i),
                        icon: Icon(
                          i == index
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 18,
                        ),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _HeroTile extends StatelessWidget {
  const _HeroTile({
    required this.item,
    required this.minHeight,
    this.backgroundOverride,
  });
  final double minHeight;
  final Color? backgroundOverride;
  final Item item;
  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>(), info = m.cachedInfo(item);
    final backdrop = artUri(info?.backdropURL?.toString());
    final colors = MediaQuery.highContrastOf(context)
        ? null
        : Theme.of(context).extension<InterfaceColorTheme>()?.colors;
    final rating = info?.rating ?? double.tryParse('${item.rating}');
    return LayoutBuilder(
      builder: (context, c) => SizedBox(
        width: c.maxWidth,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Card(
            clipBehavior: Clip.antiAlias,
            margin: EdgeInsets.zero,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color:
                        backgroundOverride ??
                        interfaceColor(
                          context,
                          InterfaceColorRole.hero,
                          const Color(0xff101729),
                        ),
                    child: EntertainmentBackdrop(
                      item: item,
                      child: ArtworkImage(
                        url:
                            backdrop ??
                            artUri(info?.posterURL?.toString()) ??
                            artUri(item.icon),
                        fit: backdrop == null ? BoxFit.contain : BoxFit.cover,
                        maxPixel: 1280,
                        placeholder: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xff25375b), Color(0xff101729)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient:
                          colors?.gradients['hero']?.render() ??
                          LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: .2),
                              Colors.black.withValues(alpha: .92),
                            ],
                          ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 64),
                      Text(
                        info?.title ?? item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: interfaceColor(
                            context,
                            InterfaceColorRole.widgetTitle,
                            Colors.white,
                          ),
                          fontWeight: FontWeight.w700,
                          fontSize: c.maxWidth < 450 ? 20 : 26,
                        ),
                      ),
                      if (rating != null && rating > 0 && rating <= 10)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '★ ${rating.toStringAsFixed(1)}',
                            style: TextStyle(
                              color: interfaceColor(
                                context,
                                InterfaceColorRole.text,
                                Colors.white,
                              ),
                            ),
                          ),
                        ),
                      if (info?.plot case final plot?
                          when plot.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            plot,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: interfaceColor(
                                context,
                                InterfaceColorRole.text,
                                Colors.white,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilledButton.icon(
                            onPressed: () => item.type == ItemType.series
                                ? openItem(context, item)
                                : playItem(context, item),
                            icon: const Icon(Icons.play_arrow),
                            label: Text(
                              item.type == ItemType.series
                                  ? 'Episodes'
                                  : 'Play',
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () => openItem(context, item),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white70),
                            ),
                            child: const Text('View Details'),
                          ),
                          IconButton(
                            tooltip: m.isFavorite(item)
                                ? 'Remove favorite'
                                : 'Add favorite',
                            onPressed: () => m.toggleFavorite(item),
                            color: Colors.white,
                            icon: Icon(
                              m.isFavorite(item)
                                  ? Icons.star
                                  : Icons.star_border,
                            ),
                          ),
                        ],
                      ),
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
