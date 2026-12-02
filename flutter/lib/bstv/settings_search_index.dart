/// Labels for real existing controls, grouped by their live Settings destination.
const individualSettings = <String, List<String>>{
  'recovery': ['Factory reset application', 'Backup', 'Restore backup', 'Recover default appearance', 'Clear history'],
  'updates': ['Check for updates', 'Update notifications', 'Install update'],
  'themes': ['Light mode', 'Dark mode', 'System appearance'],
  'backgrounds': ['Wallpaper', 'Background image', 'Readability overlay', 'Command Center'],
  'metadata': ['Ratings', 'Metadata providers', 'Artwork', 'Rating badges'],
  'privacy': ['Privacy', 'Local data', 'Network connections'],
  'sources': [
    'Add source',
    'Provider accounts',
    'Refresh source',
    'Saved credentials',
  ],
  'general': ['Language', 'Update playlists', 'Refresh interval', 'Appearance'],
  'storage': ['Downloads', 'Storage Locations', 'Movie and series folders'],
  'storage-locations': [
    'Movie folder',
    'TV series folder',
    'Choose folder',
    'Validate storage',
    'Use app storage',
  ],
  'library': [
    'Hidden categories',
    'Favorites',
  ],
  'help': ['Demo Mode', 'Tutorial', 'Privacy', 'Updates'],
  'about-updates': [
    'Version',
    'Build number',
    'Check for Updates',
    'Update notifications',
    'Release information',
    'Changelog',
    'Developer information',
    'IPTV disclaimer',
    'Privacy',
    'Open-source licenses',
  ],
  'colors': [
    'Application background',
    'Dashboard background',
    'Primary text',
    'Secondary text',
    'HEX',
    'RGB',
    'Color palettes',
    'Gradients',
    'Opacity',
  ],
  'effects': [
    'Gradient card outlines',
    'Layered panel shading',
    'Border thickness',
    'Border opacity',
    'Panel opacity',
    'Surface elevation',
    'Poster corners',
    'Control and dialog corners',
    'Poster width',
    'Phone content density',
    'Tablet content density',
    'Windows content density',
  ],
  'profiles': [
    'Create profile',
    'Duplicate profile',
    'Default profile',
    'Import profile',
  ],
  'appearance': [
    'Premium development appearance',
    'BattleStation Midnight',
    'Navy Command',
    'Dashboard layout',
    'Text size',
  ],
  'navigation': [
    'Navigation position',
    'Navigation order',
    'Reduced motion',
    'TV density',
  ],
};
bool matchesSettings(String text, String query) => query
    .toLowerCase()
    .trim()
    .split(RegExp(r'\s+'))
    .where((s) => s.isNotEmpty)
    .every(text.toLowerCase().contains);
List<String> matchingSettings(String id, String query) =>
    (individualSettings[id] ?? const <String>[])
        .where((s) => matchesSettings(s, query))
        .toList();
