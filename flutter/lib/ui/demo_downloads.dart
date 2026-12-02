// Isolated in-memory simulation. No HTTP, files, provider state or preferences.
import 'dart:async';

import 'package:iptvmac/core/models.dart';

import 'package:flutter/material.dart';

enum DemoTransferState { running, paused, cancelled, done }

class DemoTransfer {
  DemoTransfer(this.title, {this.type = ItemType.movie});
  final ItemType type;
  final String title;
  double progress = 0;
  DemoTransferState state = DemoTransferState.running;
}

class DemoDownloads extends ChangeNotifier {
  final entries = <DemoTransfer>[];
  Timer? _timer;
  void start(String title, {ItemType type = ItemType.movie}) {
    if (type == ItemType.live) return;
    if (entries.any(
      (e) => e.title == title && e.state != DemoTransferState.cancelled,
    )) {
      return;
    }
    entries.removeWhere((e) => e.title == title);
    entries.add(DemoTransfer(title, type: type));
    _clock();
    notifyListeners();
  }

  void _clock() {
    if (entries.any((e) => e.state == DemoTransferState.running)) {
      _timer ??= Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => advance(.025),
      );
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void advance(double amount) {
    for (final e in entries.where(
      (e) => e.state == DemoTransferState.running,
    )) {
      e.progress = (e.progress + amount).clamp(0, 1);
      if (e.progress >= 1) e.state = DemoTransferState.done;
    }
    _clock();
    notifyListeners();
  }

  void pause(DemoTransfer e) {
    if (e.state == DemoTransferState.running) {
      e.state = DemoTransferState.paused;
    }
    _clock();
    notifyListeners();
  }

  void resume(DemoTransfer e) {
    if (e.state == DemoTransferState.paused) {
      e.state = DemoTransferState.running;
    }
    _clock();
    notifyListeners();
  }

  void cancel(DemoTransfer e) {
    e.state = DemoTransferState.cancelled;
    e.progress = 0;
    _clock();
    notifyListeners();
  }

  void remove(DemoTransfer entry) {
    entries.remove(entry);
    _clock();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class DemoActivityScreen extends StatefulWidget {
  const DemoActivityScreen({
    super.key,
    required this.downloads,
    required this.titles,
    required this.favorites,
    required this.watching,
  });
  final DemoDownloads downloads;
  final List<String> titles;
  final Set<String> favorites;
  final Map<String, double> watching;
  @override
  State<DemoActivityScreen> createState() => _DemoActivityScreenState();
}

class _DemoActivityScreenState extends State<DemoActivityScreen> {
  int accent = 0xff7838d6;
  bool reducedMotion = false;
  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Color(accent),
        brightness: Theme.of(context).brightness,
      ),
    ),
    child: DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Demo sandbox'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Library'),
              Tab(text: 'Downloads'),
              Tab(text: 'Appearance'),
            ],
          ),
        ),
        body: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reducedMotion),
          child: TabBarView(
            children: [
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'FICTIONAL DEMO — Favorites and viewing progress below exist only in this demo session. No content is played.',
                  ),
                  for (final title in widget.titles)
                    Card(
                      child: ListTile(
                        title: Text(title),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.watching.containsKey(title))
                              LinearProgressIndicator(
                                value: widget.watching[title],
                              ),
                            TextButton(
                              onPressed: () =>
                                  setState(() => widget.watching[title] = .35),
                              child: const Text('Simulate continue watching'),
                            ),
                          ],
                        ),
                        trailing: IconButton(
                          tooltip: widget.favorites.contains(title)
                              ? 'Remove demo favorite'
                              : 'Add demo favorite',
                          icon: Icon(
                            widget.favorites.contains(title)
                                ? Icons.star
                                : Icons.star_border,
                          ),
                          onPressed: () => setState(() {
                            if (!widget.favorites.add(title)) {
                              widget.favorites.remove(title);
                            }
                          }),
                        ),
                      ),
                    ),
                ],
              ),
              AnimatedBuilder(
                animation: widget.downloads,
                builder: (_, _) => ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'SIMULATED DOWNLOADS — No network requests, storage permissions or files. Rates and ETA are fictional.',
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final title in widget.titles.take(4))
                          OutlinedButton(
                            onPressed: () => widget.downloads.start(title),
                            child: Text('Simulate: $title'),
                          ),
                      ],
                    ),
                    for (final e in widget.downloads.entries)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.title),
                              Text(
                                '${e.state.name} · ${(e.progress * 100).round()}% · ${e.state == DemoTransferState.running ? '80 MB/s · ETA ${((1 - e.progress) * 10).ceil()}s (simulated)' : 'simulation'}',
                              ),
                              LinearProgressIndicator(value: e.progress),
                              Wrap(
                                children: [
                                  if (e.state == DemoTransferState.running)
                                    TextButton(
                                      onPressed: () =>
                                          widget.downloads.pause(e),
                                      child: const Text('Pause'),
                                    ),
                                  if (e.state == DemoTransferState.paused)
                                    TextButton(
                                      onPressed: () =>
                                          widget.downloads.resume(e),
                                      child: const Text('Resume'),
                                    ),
                                  if (e.state == DemoTransferState.cancelled)
                                    TextButton(
                                      onPressed: () =>
                                          widget.downloads.start(e.title),
                                      child: const Text('Retry'),
                                    ),
                                  if (e.state != DemoTransferState.done &&
                                      e.state != DemoTransferState.cancelled)
                                    TextButton(
                                      onPressed: () =>
                                          widget.downloads.cancel(e),
                                      child: const Text('Cancel'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Sandbox appearance and reward palette previews never change your real profiles or unlock progress.',
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final color in [
                        0xff7838d6,
                        0xff17648b,
                        0xffad841a,
                        0xff178a62,
                      ])
                        ChoiceChip(
                          label: Text(
                            '#${color.toRadixString(16).substring(2)}',
                          ),
                          selected: accent == color,
                          avatar: CircleAvatar(backgroundColor: Color(color)),
                          onSelected: (_) => setState(() => accent = color),
                        ),
                    ],
                  ),
                  SwitchListTile(
                    title: const Text('Reduced motion in this sandbox'),
                    value: reducedMotion,
                    onChanged: (v) => setState(() => reducedMotion = v),
                  ),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Fictional collection preview'),
                    ),
                  ),
                  FilledButton(
                    onPressed: () {},
                    child: const Text('Sample button'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
