import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/entertainment_evolution.dart';
import 'package:iptvmac/core/search.dart';
import 'package:iptvmac/ui/play.dart';
import 'package:iptvmac/ui/tv.dart';

class StreamingSearch extends StatefulWidget {
  const StreamingSearch({super.key, this.demo = false});
  final bool demo;
  @override
  State<StreamingSearch> createState() => _StreamingSearchState();
}

class _StreamingSearchState extends State<StreamingSearch> {
  static const historyKey = 'streaming.search.history.v1';
  final text = TextEditingController();
  Timer? debounce;
  List<String> history = [];
  List<Item> results = [];
  ItemType? type;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (widget.demo) return;
    final p = await SharedPreferences.getInstance();
    if (mounted) {
      setState(
        () => history = (p.getStringList(historyKey) ?? [])
            .where((s) => s.length <= 160)
            .take(16)
            .toList(),
      );
    }
  }

  Future<void> persist() async {
    if (!widget.demo) {
      await (await SharedPreferences.getInstance()).setStringList(
        historyKey,
        history,
      );
    }
  }

  void search() {
    if (!mounted) return;
    final m = context.read<LibraryModel>();
    final types = type == null
        ? [
            ItemType.movie,
            ItemType.series,
            if (BstvIdentity.name != 'GET ETV') ItemType.live,
          ]
        : [type!];
    setState(
      () => results = EntertainmentStore(m.db.raw).consolidateVersions(
        m.categoryFilter.visible([
        for (final t in types)
          ...Search.run(
            m.db.raw,
            SearchRequest(
              text: text.text,
              accountId: m.allPlaylists ? null : m.account?.id,
              type: t,
              limit: 100,
            ),
          ),
        ], m.db.raw),
      ),
    );
  }

  void submit(String value) {
    text.text = value;
    search();
    if (value.trim().isEmpty) return;
    setState(
      () => history = [
        value.trim().substring(0, value.trim().length.clamp(0, 160)),
        ...history.where((s) => s != value.trim()),
      ].take(16).toList(),
    );
    persist();
  }

  @override
  void dispose() {
    debounce?.cancel();
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Search')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TvEditable(
            builder: (_, node, readOnly, done) => TextField(
              key: const Key('hub-search'),
              controller: text,
              focusNode: node,
              readOnly: readOnly,
              onChanged: (_) {
                debounce?.cancel();
                debounce = Timer(const Duration(milliseconds: 220), search);
              },
              onSubmitted: (v) {
                done();
                submit(v);
              },
              decoration: const InputDecoration(
                labelText: 'Search Movies & Series',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final t in <ItemType?>[
              null,
              ItemType.movie,
              ItemType.series,
              if (BstvIdentity.name != 'GET ETV') ItemType.live,
            ])
              ChoiceChip(
                label: Text(switch(t){ItemType.movie=>'Movies',ItemType.series=>'Series',ItemType.live=>'Channels',_=>'All'}),
                selected: type == t,
                onSelected: (_) {
                  setState(() => type = t);
                  search();
                },
              ),
          ],
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) => Row(
              children: [
                if (c.maxWidth >= 650)
                  SizedBox(
                    width: 210,
                    child: ListView(
                      children: [
                        ListTile(
                          title: const Text('Recent searches'),
                          trailing: IconButton(
                            tooltip: 'Clear history',
                            onPressed: () {
                              setState(() => history = []);
                              persist();
                            },
                            icon: const Icon(Icons.delete_sweep),
                          ),
                        ),
                        for (final h in history)
                          ListTile(
                            title: Text(h, maxLines: 2),
                            onTap: () => submit(h),
                            trailing: IconButton(
                              tooltip: 'Remove search',
                              onPressed: () {
                                setState(() => history.remove(h));
                                persist();
                              },
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: results.isEmpty
                      ? const Center(
                          child: Text(
                            'Enter a title to search. No matching titles yet.',
                          ),
                        )
                      : ListView.builder(
                          itemCount: results.length,
                          itemBuilder: (context, i) {
                            final item = results[i];
                            return ListTile(
                              leading: Icon(
                                item.type == ItemType.live
                                    ? Icons.live_tv
                                    : Icons.movie_outlined,
                              ),
                              title: Text(item.name),
                              subtitle: Text(switch(item.type){ItemType.movie=>'Movie',ItemType.series=>'Series',ItemType.live=>'Channel'}),
                              onTap: () => openItem(context, item),
                            );
                          },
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
