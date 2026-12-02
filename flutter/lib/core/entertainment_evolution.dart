import 'content_rating.dart';

// Local, edition-owned entertainment preferences. Provider rows stay untouched.
import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'item_info.dart';
import 'library_organizer.dart';
import 'models.dart';

class EntertainmentStore {
  EntertainmentStore(this.db);
  final Database db;
  static const schema = '''CREATE TABLE entertainment_record(
    kind TEXT NOT NULL, id TEXT NOT NULL, data TEXT NOT NULL,
    PRIMARY KEY(kind,id));''';
  Map<String, dynamic> get(String kind, String id) {
    final rows = db.select(
      'SELECT data FROM entertainment_record WHERE kind=? AND id=?',
      [kind, id],
    );
    if (rows.isEmpty) return {};
    try {
      return Map<String, dynamic>.from(
        jsonDecode(rows.first['data'] as String) as Map,
      );
    } catch (_) {
      return {};
    }
  }

  void put(String kind, String id, Map<String, dynamic> data) {
    if (jsonEncode(data).length > 262144)
      throw const FormatException('Local record too large.');
    db.execute(
      'INSERT INTO entertainment_record(kind,id,data) VALUES(?,?,?) ON CONFLICT(kind,id) DO UPDATE SET data=excluded.data',
      [kind, id, jsonEncode(data)],
    );
  }

  void remove(String kind, String id) => db.execute(
    'DELETE FROM entertainment_record WHERE kind=? AND id=?',
    [kind, id],
  );
  Map<String, Map<String, dynamic>> all(String kind) => {
    for (final row in db.select(
      'SELECT id FROM entertainment_record WHERE kind=?',
      [kind],
    ))
      row['id'] as String: get(kind, row['id'] as String),
  };
  Map<String, dynamic> get settings => {
    ...defaults,
    ...get('settings', 'global'),
  };
  static const defaults = <String, dynamic>{
    'metadataProvider': 'Automatic',
    'ratingProvider': 'Automatic',
    'providerPriority':
        'IPTV provider,TMDb,IMDb,Rotten Tomatoes,Metacritic,Trakt',
    'fallback': true,
    'cache': true,
    'refresh': true,
    'offline': false,
    'posterRatings': true,
    'detailRatings': true,
    'movieRatings': true,
    'seriesRatings': true,
    'multipleRatings': true,
    'badgePosition': 'topRight',
    'badgeSize': 12.0,
    'badgeOpacity': .9,
    'badgeBackground': 0xFF101820,
    'badgeText': 0xFFFFFFFF,
    'preferredGenres': '',
    'excludedGenres': '',
    'excludedPeople': '',
    'excludedKeywords': '',
    'notifications': false,
    'seasonal': true,
    'smart': true,
    'statistics': true,
    'groupVersions': false,
    'detailOrder': 'plot,director,cast,country',
    'hiddenDetails': '',
  };
  void setting(String name, dynamic value) {
    if (!defaults.containsKey(name))
      throw const FormatException('Unknown preference.');
    final next = settings..[name] = value;
    validateSettings(next);
    put('settings', 'global', next);
  }

  static void validateSettings(Map<String, dynamic> value) {
    for (final e in value.entries) {
      final expected = defaults[e.key];
      if (expected == null ||
          (expected is bool && e.value is! bool) ||
          (expected is String &&
              (e.value is! String || (e.value as String).length > 2000)) ||
          (expected is num &&
              (e.value is! num || !(e.value as num).isFinite))) {
        throw const FormatException('Invalid metadata preference.');
      }
    }
    final order = words(value['detailOrder'] as String),
        hidden = words(value['hiddenDetails'] as String);
    if (order.length != 4 ||
        order.toSet().length != 4 ||
        !order.toSet().containsAll({'plot', 'director', 'cast', 'country'}) ||
        hidden.any((v) => !order.contains(v)))
      throw const FormatException('Invalid information section order.');
    for (final color in ['badgeText', 'badgeBackground']) {
      if (value[color] is! int || value[color] < 0 || value[color] > 0xffffffff)
        throw const FormatException('Invalid badge color.');
    }
    final priority = (value['providerPriority'] as String)
        .split(',')
        .map((p) => p.trim())
        .toList();
    if (priority.length != ContentRating.providers.length ||
        priority.toSet().length != priority.length ||
        !priority.toSet().containsAll(ContentRating.providers))
      throw const FormatException(
        'Provider priority must include each supported rating source exactly once.',
      );
    if (!providers.contains(value['metadataProvider']) ||
        !providers.contains(value['ratingProvider']) ||
        ![
          'topLeft',
          'topRight',
          'bottomLeft',
          'bottomRight',
        ].contains(value['badgePosition']) ||
        (value['badgeSize'] as num) < 10 ||
        (value['badgeSize'] as num) > 28 ||
        (value['badgeOpacity'] as num) < .2 ||
        (value['badgeOpacity'] as num) > 1) {
      throw const FormatException('Invalid provider or badge setting.');
    }
  }

  static const providers = [
    'Automatic',
    'IPTV provider',
    'TMDb',
    'IMDb',
    'Rotten Tomatoes',
    'Metacritic',
    'Trakt',
  ];
  static String providerStatus(String name) =>
      name == 'Automatic' || name == 'IPTV provider'
      ? 'Uses metadata already supplied by your IPTV provider. No external connection.'
      : 'Unavailable: an authorized provider adapter and access configuration are required. No request has been sent.';
  bool hidden(Item item) => get('title', libraryKey(item))['hidden'] == true;
  void flag(Item item, String name, dynamic value) {
    if (!['hidden', 'excluded', 'priority'].contains(name) ||
        item.type == ItemType.live)
      throw const FormatException('Unsupported title setting.');
    if (name != 'priority' && value is! bool)
      throw const FormatException('Expected an enabled/disabled value.');
    if (name == 'priority' &&
        ![
          'High Priority',
          'Watch Soon',
          'Watch Later',
          'Not Interested',
          'Normal',
        ].contains(value))
      throw const FormatException('Invalid priority.');
    put(
      'title',
      libraryKey(item),
      get('title', libraryKey(item))..[name] = value,
    );
  }

  ItemInfo effectiveInfo(Item item, ItemInfo? original) {
    final json = {
      ...(original?.toJson() ?? <String, dynamic>{}),
      ...get('metadata', libraryKey(item)),
    };
    return ItemInfo.fromJson(json);
  }

  void overrideInfo(Item item, Map<String, dynamic> fields) {
    const allowed = {
      'title',
      'plot',
      'genre',
      'cast',
      'director',
      'year',
      'durationMinutes',
      'posterURL',
      'backdropURL',
    };
    if (fields.keys.any((k) => !allowed.contains(k)))
      throw const FormatException('Unsupported metadata field.');
    for (final key in ['posterURL', 'backdropURL']) {
      if (fields[key] != null) {
        final uri = Uri.tryParse(fields[key] as String);
        if (uri == null ||
            !['https', 'http'].contains(uri.scheme) ||
            uri.userInfo.isNotEmpty)
          throw const FormatException(
            'Artwork must use a valid HTTP(S) URL without credentials.',
          );
      }
    }
    if (fields.values.any(
      (v) => v is String && (v.length > 8000 || v.contains('\u0000')),
    ))
      throw const FormatException('Metadata text is too long.');
    final info = ItemInfo.fromJson(fields);
    if (info.year != null && (info.year! < 1800 || info.year! > 2200) ||
        info.durationMinutes != null &&
            (info.durationMinutes! < 1 || info.durationMinutes! > 100000) ||
        info.rating != null && (info.rating! < 0 || info.rating! > 10))
      throw const FormatException('Invalid year, runtime or rating.');
    put('metadata', libraryKey(item), fields);
  }

  String title(Item item) =>
      get('metadata', libraryKey(item))['title'] as String? ?? item.name;
  Item effectiveItem(Item item) {
    final fields = get('metadata', libraryKey(item));
    if (fields.isEmpty) return item;
    return Item(
      id: item.id,
      accountId: item.accountId,
      type: item.type,
      name: fields['title'] as String? ?? item.name,
      streamId: item.streamId,
      categoryId: item.categoryId,
      icon: fields['posterURL'] as String? ?? item.icon,
      rating: item.rating,
      containerExt: item.containerExt,
      directURL: item.directURL,
      tvArchive: item.tvArchive,
      archiveDays: item.archiveDays,
      epgChannelId: item.epgChannelId,
    );
  }

  List<ContentRating> ratings(
    Item item,
    ItemInfo? info, {
    Map<String, dynamic>? policy,
  }) {
    final s = policy ?? settings;
    if (item.type == ItemType.live ||
        s[item.type == ItemType.movie ? 'movieRatings' : 'seriesRatings'] !=
            true)
      return [];
    final base = info?.rating ?? double.tryParse(item.rating ?? '');
    final available = <ContentRating>[
      if (base != null && base > 0 && base <= 10)
        ContentRating('IPTV provider', base, 10),
      ...?info?.ratings,
    ];
    final priority = (s['providerPriority'] as String)
        .split(',')
        .map((v) => v.trim())
        .toList();
    available.sort(
      (a, b) =>
          priority.indexOf(a.provider).compareTo(priority.indexOf(b.provider)),
    );
    final chosen = s['ratingProvider'] as String;
    final preferred = chosen == 'Automatic'
        ? available
        : available.where((r) => r.provider == chosen).toList();
    final primary =
        preferred.firstOrNull ??
        (s['fallback'] == true ? available.firstOrNull : null);
    if (primary == null) return [];
    return [
      primary,
      if (s['multipleRatings'] == true)
        for (final r in available)
          if (r.provider != primary.provider || r.kind != primary.kind) r,
    ];
  }

  double? rating(Item item, ItemInfo? info, {Map<String, dynamic>? policy}) =>
      ratings(item, info, policy: policy).firstOrNull?.normalized;

  bool excluded(
    LibraryTitle title, {
    Map<String, dynamic>? flags,
    Map<String, dynamic>? policy,
  }) {
    flags ??= get('title', title.key);
    final s = policy ?? settings;
    bool contains(String field, String? text) =>
        words(s[field] as String)
            .any((word) => (text ?? '').toLowerCase().contains(word));
    return flags['hidden'] == true ||
        flags['excluded'] == true ||
        flags['priority'] == 'Not Interested' ||
        contains('excludedGenres', title.info?.genre) ||
        contains(
          'excludedPeople',
          '${title.info?.cast ?? ''} ${title.info?.director ?? ''}',
        ) ||
        contains(
          'excludedKeywords',
          '${title.item.name} ${title.info?.plot ?? ''}',
        );
  }

  List<LibraryTitle> personalized(Iterable<LibraryTitle> source) {
    final s = settings, flags = all('title');
    final result = source
        .where((t) => !excluded(t, flags: flags[t.key] ?? {}, policy: s))
        .toList();
    final genres = words(s['preferredGenres'] as String);
    int score(LibraryTitle t) {
      final p = flags[t.key]?['priority'];
      return (p == 'High Priority'
              ? 300
              : p == 'Watch Soon'
              ? 200
              : p == 'Watch Later'
              ? 50
              : 0) +
          genres
                  .where((g) => (t.info?.genre ?? '').toLowerCase().contains(g))
                  .length *
              20;
    }

    result.sort((a, b) => score(b).compareTo(score(a)));
    return result;
  }

  void ensureSeasonal(int account) {
    if (settings['seasonal'] != true ||
        get('initialization', '$account')['seasonal'] == true)
      return;
    for (final name in seasons.keys) {
      addSeason(account, name);
    }
    put('initialization', '$account', {'seasonal': true});
  }

  void addViewing(Item item, double seconds, DateTime now) {
    if (settings['statistics'] != true ||
        !seconds.isFinite ||
        seconds <= 0 ||
        seconds > 180)
      return;
    final date = now.toLocal().toIso8601String().substring(0, 10);
    final id = '${libraryKey(item)}:$date', before = get('activity', id);
    put('activity', id, {
      'key': libraryKey(item),
      'day': date,
      'seconds': ((before['seconds'] ?? 0) as num) + seconds,
      'type': item.type.name,
    });
  }

  static List<String> words(String text) => text
      .split(',')
      .map((s) => s.trim().toLowerCase())
      .where((s) => s.isNotEmpty)
      .toList();

  String createGroup(
    int account,
    String name, {
    bool watchlist = false,
    Map<String, dynamic>? rule,
  }) {
    if (rule != null) SmartRule.fromJson(rule);
    final id = LibraryOrganizer.createCollection(db, account, name);
    configureGroup(id, {
      'watchlist': watchlist,
      'position': all('group').length,
      if (rule != null) 'rule': rule,
    });
    return id;
  }

  void configureGroup(String id, Map<String, dynamic> config) {
    validateState([
      {'kind': 'group', 'id': id, 'data': config},
    ]);
    final group = db.select(
      'SELECT accountId FROM library_collection WHERE id=?',
      [id],
    );
    if (group.isEmpty)
      throw const FormatException('Collection no longer exists.');
    final parent = config['parent'];
    if (parent != null && parent != '') {
      final owner = db.select(
        'SELECT accountId FROM library_collection WHERE id=?',
        [parent],
      );
      if (owner.isEmpty || owner.first['accountId'] != group.first['accountId'])
        throw const FormatException('Parent must belong to the same playlist.');
      var cursor = parent as String;
      final seen = {id};
      while (cursor.isNotEmpty) {
        if (!seen.add(cursor))
          throw const FormatException('Collections cannot contain a cycle.');
        cursor = get('group', cursor)['parent'] as String? ?? '';
      }
    }
    if (config['rule'] != null)
      SmartRule.fromJson(Map<String, dynamic>.from(config['rule'] as Map));
    put('group', id, config);
  }

  List<LibraryTitle> members(
    MediaCollection group,
    OrganizedLibrary library, {
    DateTime? date,
  }) {
    final config = get('group', group.id), rule = config['rule'];
    final now = date ?? DateTime.now();
    if (config['enabled'] == false ||
        config['seasonal'] == true && settings['seasonal'] != true)
      return [];
    if (config['start'] is String && config['end'] is String) {
      final day = now.month * 100 + now.day,
          start = int.parse((config['start'] as String).replaceAll('-', '')),
          end = int.parse((config['end'] as String).replaceAll('-', ''));
      if (start <= end ? day < start || day > end : day < start && day > end)
        return [];
    }
    if (rule != null && settings['smart'] == true) {
      final parsed = SmartRule.fromJson(Map<String, dynamic>.from(rule as Map));
      return library.titles
          .where(
            (t) => t.item.accountId == group.accountId && parsed.matches(t),
          )
          .toList();
    }
    return group.available;
  }

  static const seasons = <String, (String, String, String)>{
    'Christmas': ('12-01', '12-31', 'christmas,santa,noel'),
    'Halloween': ('10-01', '10-31', 'halloween,haunted,ghost'),
    'Thanksgiving': ('11-01', '11-30', 'thanksgiving'),
    "Valentine's Day": ('02-01', '02-15', 'valentine,love,romance'),
    'Summer': ('06-01', '08-31', 'summer,beach'),
    'Winter': ('12-01', '02-28', 'winter,snow'),
    'Easter': ('03-01', '04-30', 'easter'),
  };
  void addSeason(int account, String name) {
    final season = seasons[name];
    if (season == null) throw const FormatException('Unknown season.');
    final id = createGroup(account, name, rule: {'keywords': season.$3});
    configureGroup(id, {
      ...get('group', id),
      'seasonal': true,
      'start': season.$1,
      'end': season.$2,
      'enabled': true,
    });
  }

  List<MediaCollection> sortedGroups(
    OrganizedLibrary library, {
    required bool watchlists,
  }) =>
      library.collections
          .where((c) => (get('group', c.id)['watchlist'] == true) == watchlists)
          .toList()
        ..sort(
          (a, b) => ((get('group', a.id)['position'] ?? 0) as num).compareTo(
            (get('group', b.id)['position'] ?? 0) as num,
          ),
        );
  void moveGroup(String id, int delta) {
    final owner = db.select(
      'SELECT accountId FROM library_collection WHERE id=?',
      [id],
    );
    if (owner.isEmpty) return;
    final config = all('group'), watchlist = config[id]?['watchlist'] == true;
    final ids =
        db
            .select('SELECT id FROM library_collection WHERE accountId=?', [
              owner.first['accountId'],
            ])
            .map((r) => r['id'] as String)
            .where((key) => (config[key]?['watchlist'] == true) == watchlist)
            .toList()
          ..sort(
            (a, b) => ((config[a]?['position'] ?? 0) as num).compareTo(
              (config[b]?['position'] ?? 0) as num,
            ),
          );
    final from = ids.indexOf(id);
    if (from < 0) return;
    final to = (from + delta).clamp(0, ids.length - 1);
    ids.removeAt(from);
    ids.insert(to, id);
    for (final (i, key) in ids.indexed) {
      put('group', key, {...?config[key], 'position': i});
    }
  }

  /// Shares only portable title references and collection configuration.
  /// A selected subtree is self-contained; parents outside it are not exported.
  String exportCollection(MediaCollection group, OrganizedLibrary library) {
    final seen = <String>{};
    Map<String, dynamic> encode(MediaCollection node, int depth) {
      if (depth > 16 || !seen.add(node.id) || seen.length > 64) {
        throw const FormatException(
          'Collection nesting exceeds sharing limits.',
        );
      }
      final config = Map<String, dynamic>.from(get('group', node.id))
        ..remove('parent');
      final children =
          library.collections
              .where(
                (g) =>
                    g.accountId == node.accountId &&
                    get('group', g.id)['parent'] == node.id,
              )
              .toList()
            ..sort(
              (a, b) => ((get('group', a.id)['position'] ?? 0) as num)
                  .compareTo((get('group', b.id)['position'] ?? 0) as num),
            );
      return {
        'name': node.name,
        'description': node.description,
        'config': config,
        // Do not lose manual members of inactive seasonal collections.
        'titles': [
          for (final title in node.available)
            {
              'title': title.item.name,
              'type': title.item.type.name,
              'year': title.year,
            },
        ],
        'children': [for (final child in children) encode(child, depth + 1)],
      };
    }

    final result = jsonEncode({
      'format': 'tv-collection',
      'version': 2,
      ...encode(group, 0),
    });
    if (result.length > 262144) {
      throw const FormatException('Collection file too large.');
    }
    return result;
  }

  String importCollection(
    String content,
    int account,
    OrganizedLibrary library,
  ) {
    if (content.length > 262144) {
      throw const FormatException('Collection file too large.');
    }
    final raw = jsonDecode(content);
    if (raw is! Map ||
        raw['format'] != 'tv-collection' ||
        ![1, 2].contains(raw['version'])) {
      throw const FormatException('Unsupported collection format.');
    }
    final version = raw['version'];
    var nodes = 0, titles = 0;
    Map<String, dynamic> validate(
      dynamic input,
      int depth, {
      bool root = false,
    }) {
      if (input is! Map || depth > 16 || ++nodes > 64) {
        throw const FormatException(
          'Collection nesting exceeds sharing limits.',
        );
      }
      final allowed = {
        'name',
        'description',
        'titles',
        if (root) ...['format', 'version'],
        if (version == 1) 'rule' else ...['config', 'children'],
      };
      if (input.keys.any((k) => !allowed.contains(k)) ||
          input['name'] is! String ||
          (input['name'] as String).trim().isEmpty ||
          (input['name'] as String).length > 120 ||
          (input['description'] != null &&
              (input['description'] is! String ||
                  (input['description'] as String).length > 2000)) ||
          input['titles'] is! List) {
        throw const FormatException('Invalid collection configuration.');
      }
      final config = version == 1
          ? <String, dynamic>{if (input['rule'] != null) 'rule': input['rule']}
          : input['config'];
      if (config is! Map || config.containsKey('parent')) {
        throw const FormatException(
          'Invalid portable collection configuration.',
        );
      }
      validateState([
        {'kind': 'group', 'id': 'portable', 'data': config},
      ]);
      for (final ref in input['titles'] as List) {
        if (++titles > 5000 ||
            ref is! Map ||
            ref.keys.any((k) => !{'title', 'type', 'year'}.contains(k)) ||
            ref['title'] is! String ||
            (ref['title'] as String).length > 500 ||
            !['movie', 'series'].contains(ref['type']) ||
            (ref['year'] != null && ref['year'] is! int)) {
          throw const FormatException('Invalid title reference.');
        }
      }
      final children = version == 1 ? <dynamic>[] : input['children'];
      if (children is! List) {
        throw const FormatException('Invalid nested collections.');
      }
      return {
        ...Map<String, dynamic>.from(input),
        'config': Map<String, dynamic>.from(config),
        'children': [for (final child in children) validate(child, depth + 1)],
      };
    }

    final tree = validate(raw, 0, root: true);
    String matchKey(String name, String type, int? year) =>
        jsonEncode([name.toLowerCase(), type, year]);
    final index = <String, List<LibraryTitle>>{};
    for (final title in library.titles.where(
      (t) => t.item.accountId == account,
    )) {
      for (final year in {null, title.year}) {
        index
            .putIfAbsent(
              matchKey(title.item.name, title.item.type.name, year),
              () => [],
            )
            .add(title);
      }
    }
    String insert(Map<String, dynamic> node, String? parent) {
      final config = node['config'] as Map<String, dynamic>;
      final id = createGroup(account, node['name'] as String);
      LibraryOrganizer.renameCollection(
        db,
        id,
        node['name'] as String,
        node['description'] as String? ?? '',
      );
      configureGroup(id, {...config, if (parent != null) 'parent': parent});
      for (final ref in node['titles'] as List) {
        final matches =
            index[matchKey(
              ref['title'] as String,
              ref['type'] as String,
              ref['year'] as int?,
            )];
        if (matches?.length == 1) {
          LibraryOrganizer.addToCollection(db, id, matches!.single.item);
        }
      }
      for (final child in node['children'] as List) {
        insert(child as Map<String, dynamic>, id);
      }
      return id;
    }

    // Safe inside an existing write transaction as well as standalone calls.
    db.execute('SAVEPOINT portable_collection_import');
    try {
      final id = insert(tree, null);
      db.execute('RELEASE portable_collection_import');
      return id;
    } catch (_) {
      db.execute('ROLLBACK TO portable_collection_import');
      db.execute('RELEASE portable_collection_import');
      rethrow;
    }
  }

  List<Map<String, dynamic>> activity({int? accountId}) => all('activity')
      .values
      .where(
        (e) =>
            accountId == null || (e['key'] as String).startsWith('$accountId:'),
      )
      .toList();

  /// Conservative matching, never merge or remove provider rows.
  static String? versionKey(Item item, ItemInfo? info) {
    if (item.type == ItemType.live || info?.year == null) return null;
    final title = (info?.title ?? item.name)
        .toLowerCase()
        .replaceAll(RegExp(r'\b(4k|uhd|fhd|hd|sd|1080p|720p|2160p)\b'), '')
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    if (title.isEmpty) return null;
    return '${item.type.name}:$title:${info!.year}';
  }

  Map<String, List<LibraryTitle>> duplicateVersions(
    Iterable<LibraryTitle> source,
  ) {
    final groups = <String, List<LibraryTitle>>{};
    for (final t in source) {
      final key = versionKey(t.item, t.info);
      if (key != null) groups.putIfAbsent(key, () => []).add(t);
    }
    return Map.fromEntries(groups.entries.where((e) => e.value.length > 1));
  }

  String? cachedVersionKey(Item item) {
    if (item.type == ItemType.live) return null;
    final info = ItemInfoStore.cached(db, accountId: item.accountId,
      type: item.type, streamId: item.streamId, maxAge: null);
    return versionKey(item, effectiveInfo(item, info));
  }

  List<Item> consolidateVersions(List<Item> items) {
    if (settings['groupVersions'] != true) return items;
    final seen = <String>{};
    return items.where((item) {
      if (item.type == ItemType.live) return true;
      final key = cachedVersionKey(item);
      return key == null || seen.add(key);
    }).toList();
  }

  void requestTitle(String title) {
    if (all('request').length >= 200 &&
        get('request', title.trim().toLowerCase()).isEmpty)
      throw const FormatException(
        'At most 200 requested titles may be tracked.',
      );
    if (title.trim().isEmpty || title.length > 300)
      throw const FormatException('Enter a title up to 300 characters.');
    put('request', title.trim().toLowerCase(), {
      'title': title.trim(),
      'notified': false,
    });
  }

  List<String> availableRequests(OrganizedLibrary library) {
    if (settings['notifications'] != true) return [];
    final names = library.titles.map((t) => t.item.name.toLowerCase()).toSet();
    return all('request').keys.where(names.contains).toList();
  }

  List<Map<String, dynamic>> exportState() => [
    for (final row in db.select(
      'SELECT kind,id,data FROM entertainment_record',
    ))
      {
        'kind': row['kind'],
        'id': row['id'],
        'data': jsonDecode(row['data'] as String),
      },
  ];
  static void validateState(Object? input) {
    if (input is! List ||
        input.length > 100000 ||
        jsonEncode(input).length > 8000000)
      throw const FormatException('Invalid entertainment backup.');
    final parents = <String, String>{};
    for (final row in input) {
      if (row is Map && row['kind'] == 'group' && row['data'] is Map) {
        parents['${row['owner']}:${row['id']}'] =
            '${row['owner']}:${(row['data'] as Map)['parent'] ?? ''}';
      }
    }
    for (final id in parents.keys) {
      var cursor = id;
      final seen = <String>{};
      while (parents.containsKey(cursor)) {
        if (!seen.add(cursor))
          throw const FormatException('Cyclic collection archive.');
        cursor = parents[cursor]!;
      }
    }
    for (final row in input) {
      if (row is! Map ||
          row['id'] is! String ||
          (row['id'] as String).length > 1000 ||
          !{
            'title',
            'metadata',
            'settings',
            'group',
            'request',
            'activity',
            'initialization',
          }.contains(row['kind']) ||
          row['data'] is! Map)
        throw const FormatException('Invalid entertainment record.');
      final data = Map<String, dynamic>.from(row['data'] as Map);
      if (row.keys.any((k) => !{'kind', 'id', 'data', 'owner'}.contains(k)))
        throw const FormatException('Unknown archive field.');
      if (row['kind'] == 'metadata') {
        const allowed = {
          'title',
          'plot',
          'genre',
          'cast',
          'director',
          'year',
          'durationMinutes',
          'posterURL',
          'backdropURL',
        };
        if (data.keys.any((k) => !allowed.contains(k)))
          throw const FormatException('Invalid metadata archive.');
        final info = ItemInfo.fromJson(data);
        if (data.values.any((v) => v is String && v.length > 8000) ||
            info.year != null && (info.year! < 1800 || info.year! > 2200) ||
            info.durationMinutes != null &&
                (info.durationMinutes! < 1 || info.durationMinutes! > 100000))
          throw const FormatException('Invalid metadata range.');
        for (final uri in [info.posterURL, info.backdropURL]) {
          if (uri != null &&
              (!['http', 'https'].contains(uri.scheme) ||
                  uri.userInfo.isNotEmpty))
            throw const FormatException('Unsafe artwork URL.');
        }
      }
      if (row['kind'] == 'title') {
        if (data.keys.any(
          (k) => !{
            'hidden',
            'excluded',
            'priority',
            'posterAsset',
            'backdropAsset',
            'thumbnailAsset',
            'watchedOverride',
          }.contains(k),
        ))
          throw const FormatException('Invalid title flags.');
        for (final k in ['hidden', 'excluded', 'watchedOverride']) {
          if (data[k] != null && data[k] is! bool)
            throw const FormatException('Invalid title flag.');
        }
        if (data['priority'] != null &&
            ![
              'High Priority',
              'Watch Soon',
              'Watch Later',
              'Not Interested',
              'Normal',
            ].contains(data['priority']))
          throw const FormatException('Invalid priority.');
        for (final asset in [
          'posterAsset',
          'backdropAsset',
          'thumbnailAsset',
        ]) {
          if (data[asset] != null &&
              (data[asset] is! String ||
                  !RegExp(r'^[a-f0-9]{64}\.(png|jpg|webp)$')
                      .hasMatch(data[asset] as String)))
            throw const FormatException('Invalid local artwork reference.');
        }
      }
      if (row['kind'] == 'group') {
        if (data.keys.any(
          (k) => !{
            'watchlist',
            'position',
            'rule',
            'parent',
            'enabled',
            'seasonal',
            'start',
            'end',
          }.contains(k),
        ))
          throw const FormatException('Invalid group configuration.');
        if (data['rule'] != null)
          SmartRule.fromJson(Map<String, dynamic>.from(data['rule'] as Map));
        for (final k in ['watchlist', 'enabled', 'seasonal']) {
          if (data[k] != null && data[k] is! bool)
            throw const FormatException('Invalid group flag.');
        }
        if (data['position'] != null &&
            (data['position'] is! num ||
                !(data['position'] as num).isFinite ||
                data['position'] < 0))
          throw const FormatException('Invalid group order.');
        if (data['parent'] != null &&
            (data['parent'] is! String ||
                (data['parent'] as String).length > 128))
          throw const FormatException('Invalid parent reference.');
        for (final k in ['start', 'end']) {
          final v = data[k];
          if (v != null) {
            final d = DateTime.tryParse('2000-$v');
            if (v is! String ||
                !RegExp(r'^\d\d-\d\d$').hasMatch(v) ||
                d == null ||
                '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}' !=
                    v)
              throw const FormatException('Invalid seasonal date.');
          }
        }
      }
      if (row['kind'] == 'request' &&
          (data['title'] is! String ||
              (data['title'] as String).length > 300 ||
              data['notified'] is! bool))
        throw const FormatException('Invalid requested title.');
      if (row['kind'] == 'activity' &&
          (data['day'] is! String ||
              DateTime.tryParse(data['day'] as String) == null ||
              data['key'] is! String ||
              data['seconds'] is! num ||
              !(data['seconds'] as num).isFinite ||
              data['seconds'] < 0))
        throw const FormatException('Invalid viewing statistics.');
      if (row['kind'] == 'initialization' && data['seasonal'] is! bool)
        throw const FormatException('Invalid local initialization state.');
      if (row['kind'] == 'settings')
        validateSettings({
          ...defaults,
          ...Map<String, dynamic>.from(row['data'] as Map),
        });
    }
  }
}

class SmartRule {
  const SmartRule({
    this.genres = '',
    this.keywords = '',
    this.minYear,
    this.maxYear,
    this.minRating,
    this.watched = 'Any',
  });
  final String genres, keywords, watched;
  final int? minYear, maxYear;
  final double? minRating;
  factory SmartRule.fromJson(Map<String, dynamic> j) {
    if (j.keys.any(
      (k) => !{
        'genres',
        'keywords',
        'minYear',
        'maxYear',
        'minRating',
        'watched',
      }.contains(k),
    ))
      throw const FormatException('Unsupported collection rule.');
    final r = SmartRule(
      genres: j['genres'] as String? ?? '',
      keywords: j['keywords'] as String? ?? '',
      minYear: j['minYear'] as int?,
      maxYear: j['maxYear'] as int?,
      minRating: (j['minRating'] as num?)?.toDouble(),
      watched: j['watched'] as String? ?? 'Any',
    );
    if (r.genres.length > 1000 ||
        r.keywords.length > 1000 ||
        !['Any', 'Watched', 'Unwatched'].contains(r.watched) ||
        r.minRating != null &&
            (!r.minRating!.isFinite || r.minRating! < 0 || r.minRating! > 10) ||
        r.minYear != null && (r.minYear! < 1800 || r.minYear! > 2200) ||
        r.maxYear != null && (r.maxYear! < 1800 || r.maxYear! > 2200) ||
        r.minYear != null && r.maxYear != null && r.minYear! > r.maxYear!)
      throw const FormatException('Invalid collection rule.');
    return r;
  }
  Map<String, dynamic> toJson() => {
    'genres': genres,
    'keywords': keywords,
    'minYear': minYear,
    'maxYear': maxYear,
    'minRating': minRating,
    'watched': watched,
  };
  bool matches(LibraryTitle t) =>
      (minYear == null || t.year != null && t.year! >= minYear!) &&
      (maxYear == null || t.year != null && t.year! <= maxYear!) &&
      (minRating == null || t.rating != null && t.rating! >= minRating!) &&
      (watched == 'Any' || t.completed == (watched == 'Watched')) &&
      (genres.isEmpty ||
          EntertainmentStore.words(genres)
              .any((g) => (t.info?.genre ?? '').toLowerCase().contains(g))) &&
      (keywords.isEmpty ||
          EntertainmentStore.words(keywords).any(
            (k) => '${t.item.name} ${t.info?.plot ?? ''}'
                .toLowerCase()
                .contains(k),
          ));
}
