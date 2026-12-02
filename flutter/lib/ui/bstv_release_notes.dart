/// BattleStation TV release notes displayed in Settings > About.
/// Keep [pubspec.yaml] version and these entries in sync.
/// Entries describe locally prepared builds, NOT necessarily published releases.
class BstvReleaseNotes {
  const BstvReleaseNotes({
    required this.version,
    required this.name,
    required this.changes,
  });

  final String version;
  final String name;
  final List<String> changes;
}

const List<BstvReleaseNotes> bstvPublishedReleaseNotes = [
  BstvReleaseNotes(
    version: '2.14.0',
    name: 'Adaptive Experience Update - R2 development',
    changes: [
      'Native Linux runner, desktop controls and isolated storage foundation prepared.',
      'Native amd64 DEB packaging and manual Ubuntu CI workflows prepared. Verified DEB updates use explicit graphical installer handoff; native Linux execution remains pending.',
      'Existing Cinematic appearance, accounts and user preferences are preserved. This is an unpublished development checkpoint.',
    ],
  ),
  BstvReleaseNotes(
    version: '2.13.0',
    name: 'Appearance Update Recovery',
    changes: [
      'Development build 16: optional appearance-only reset when installing an update.',
      'Keep existing appearance by default; apply the installed version factory theme only on the selected newer build.',
      'Restore the previous appearance profiles and device layout from About & Updates.',
      'Preserves IPTV accounts and other non-appearance data. Local testing and remaining entertainment work pending.',
    ],
  ),
  BstvReleaseNotes(
    version: '2.12.0',
    name: 'Entertainment Evolution Update',
    changes: [
      'Development build 15: local smart collections, seasonal collections and named watchlists.',
      'Local metadata management, hidden titles, priorities, comparison and bulk organization.',
      'Metadata and rating preferences, provider availability states and configurable poster badges.',
      'Original edition Cinematic appearances and existing recovery work preserved. Verification and remaining integration are recorded separately; not a published release.',
    ],
  ),
  BstvReleaseNotes(
    version: '2.10.0',
    name: 'Content Discovery & Library Update',
    changes: [
      'Expanded local recommendations to compare shared genres, cast, director, country and provider category using cached metadata.',
      'Enabled recommendations across playlists when All Playlists is selected, while keeping provider category comparisons account-scoped.',
      'Added quick actor and director discovery actions from result cards.',
      'Added locally saved discovery filters scoped to the selected playlist, with a limit of 20 saved filters.',
      'Expanded discovery filters with country, minimum and maximum runtime, duplicate-title handling and additional sorting.',
      'Added conservative duplicate detection across playlists without deleting or merging provider items.',
      'Added direct Play / Open Series actions to Surprise Me while preserving Pick Again and details navigation.',
      'Expanded collection and franchise browsing sort options for rating and runtime; custom collection order can be used as a manually curated story order.',
      'Preserved existing franchise associations, custom collection artwork, account separation and locally stored viewing history.',
      'All discovery uses imported titles and cached metadata only; no paid services or automatic metadata downloads were added.',
    ],
  ),
  BstvReleaseNotes(
    version: '2.9.0',
    name: 'TV Navigation & Accessibility Update',
    changes: [
      'Development build 12: local testing pending.',
      'Moved update actions ahead of long release notes.',
      'Added television focus recovery after manual update checks and downloads.',
      'Added a remote-scrollable changelog and accessible installation approval.',
      'Kept existing update verification and explicit installation approval.',
      'Corrected Demo Mode installed version and simulated update-check status without making network requests.',
    ],
  ),
  BstvReleaseNotes(
    version: '2.8.0',
    name: 'Multiple Playlist Experience Update',
    changes: [
      'Build 11: published stable release.',
      'Exposed playlist switching and management for single and multiple accounts.',
      'Added a separate startup playlist preference with last-used behavior by default.',
      'Replaced the inherited Android TV banner with BattleStation TV artwork.',
    ],
  ),
  BstvReleaseNotes(
    version: '2.7.0',
    name: 'Mobile Experience, Compatibility & Customization Update',
    changes: [
      'Development build 10 â€” stable publication and final device testing pending.',
      'Expanded interface colors with grouped controls, opacity, palettes and gradient backgrounds.',
      'Added separate movie and series download destinations, including supported Android external folders.',
      'SAF downloads support direct writes and cancel/retry; pause and resume are not supported for URI tasks.',
      'Added storage rechecks and protections against losing download records when a drive is disconnected.',
      'Expanded fictional Demo Mode with simulated download controls.',
      'Improved mobile dashboard scrolling, player layout and fullscreen navigation.',
      'Verified update packages can be retained for later installation and revalidated before use.',
      'Added an interactive accent color picker with HEX and RGB inputs.',
      'Updated Windows installer styling and artwork.',
      'Configured ARM32, ARM64 and x86-64 Android builds; native playback verification pending.',
      'Added offline demo title search and session-only favorites.',
      'Added official Windows About links and current-version release notes.',
      'Improved filesystem DVR recording safeguards and manual recovery of interrupted transport-stream recordings. Direct SAF DVR recording remains unsupported.',
    ],
  ),

  BstvReleaseNotes(
    version: '2.5.0',
    name: 'Automatic Update System',
    changes: [
      'Added public GitHub release discovery with independent application and platform assets.',
      'Added version/build comparisons, stable/beta choices and persisted update preferences.',
      'Added SHA256-verified downloads, progress, cancellation and user-approved installation handoff.',
      'Preserved optional Firebase REST cloud backups and existing appearance/navigation.',
      'Mobile dashboard and playback-orientation work remains deferred to 2.6.0.',
    ],
  ),
  BstvReleaseNotes(
    version: '2.3.0',
    name: 'Secret Unlockables & Appearance',
    changes: [
      'Added an Unlockables tab in Customization Studio with locally saved rewards.',
      'Added matching mouse, touch and TV-remote Easter egg activation methods.',
      'Added exclusive BattleStation TV appearance rewards and a master reward.',
      'Appearance rewards preserve your dashboard layout and account settings.',
      'Optional Firebase cloud synchronization remains deferred.',
    ],
  ),
  BstvReleaseNotes(
    version: '2.2.1',
    name: 'Live TV Playback Stability & Navigation Customization',
    changes: [
      'Live TV failures stay inside the player instead of automatically switching to the Guide.',
      'Failed channels show Retry, Previous, Next, and playback diagnostics.',
      'Desktop Left/Right arrows switch live channels without exiting the player.',
      'Removed duplicate Cloud Sync link from Settings; sidebar entry remains.',
      'Added left/right/top/bottom navigation choices, sidebar size, icon/text display, and item visibility and ordering.',
      'BattleStation TV retains its standalone TV Guide and optional manual in-player EPG.',
    ],
  ),
  BstvReleaseNotes(
    version: '2.2.0',
    name: 'Live TV & Window Control Update',
    changes: [
      'Added Record / Schedule shortcuts in Live TV channel actions and player controls.',
      'Added a Windows-only Startup Window Size selector with monitor-aware size limits.',
      'Added optional center-on-open and remember-last-window-size settings.',
      'Expanded safe EPG date and mapping diagnostics for troubleshooting missing listings.',
      'Preserved Firebase privacy acknowledgement and independent app settings.',
      'BattleStation TV retains its TV Guide navigation entry.',
      'Prepared a secure-update configuration approach; private authenticated downloads require an authorized distribution endpoint.',
    ],
  ),

  BstvReleaseNotes(
    version: '0.2.0',
    name: 'Customization Studio Preview',
    changes: [
      'Development/testing build for Android and Windows; not a published stable release.',
      'Organized customization into five collapsible sections: Interface Presets, Appearance, Accent Color, Dashboard Widgets, and Share & Restore.',
      'Added an interface preset selector with a sample dashboard layout preview and a separate Apply action.',
      'Added Phone, Tablet, and Desktop layout preview selections.',
      'Added a fictional-content Demo Mode for exploring screens without playable streams.',
      'Expanded About with named version information, a changelog, privacy and legal notices, and open-source credits.',
      'Kept update checking optional; the BattleStation TV GitHub repository must be configured before update checks work.',
      'Included additional dashboard widget appearance and recommendation sorting controls.',
    ],
  ),
  BstvReleaseNotes(
    version: '0.1.0',
    name: 'Development Preview',
    changes: [
      'Initial development preview for Windows and Android testing.',
      'Feature availability may vary during development.',
    ],
  ),
];

BstvReleaseNotes bstvReleaseNotesFor(String version) {
  for (final release in bstvPublishedReleaseNotes) {
    if (release.version == version) return release;
  }
  return BstvReleaseNotes(
    version: version,
    name: 'BattleStation TV Update',
    changes: const [],
  );
}
