# BattleStation TV Changelog

## 2.14.0+17 - R5 Linux playback compatibility (development, unpublished)

- Retained R4 native stability fixes. Linux uses maintained system TLS trust with verification enabled; validated per-request headers preserve native User-Agent defaults and safely follow replacements.
- Added sanitized classified failures, decoded dimensions and clearer live-only retry diagnostics. Unclassified Linux failed opens use a bounded, labeled follow-up transport check; no raw URL, headers or credentials are logged. Corrected failed-open EOF ordering.
- Verified Ubuntu run 47013055471: 68 Flutter tests, 4 packaging tests, zero analyzer errors/warnings (261 info notices), seven base native cases and 22 HTTP/HTTPS network cases including public media, rendered frames, non-silent audio, authentication, retries, TLS rejection, DNS, timeout, redirects, interruptions and package lifecycle.
- Real Mint IPTV/provider, physical AMD/VA-API and reported keyboard assertion acceptance remain pending. R3/R4 rollback installers unchanged. Version unchanged; no GET Linux, Windows/Android rebuild, official release or server modification.

## 2.14.0+17 - R4 Linux playback stability (development, unpublished)

- Corrected GTK numeric locale, checked native mpv handles/readiness/disposal and canonical Linux codec diagnostics. Hardware-decoding defaults remain unchanged.
- Enabled the real distro-libmpv renderer, embedded relative plugin RPATH and excluded the unused optional Android JNI bridge from Linux.
- Ubuntu CI passed 52 Flutter regressions, 4 packaging tests, zero analyzer errors/warnings, and installed movie/episode/live playback with rendered frames, non-silent audio, switching, repeated/early disposal and graceful failure. Package lifecycle preserved synthetic data. Mint/provider/physical-GPU acceptance remains pending.
- R3 rollback preserved. Linux is BSTV-only; future normal edition outputs total five installers. No official release, production merge, Windows/Android rebuild or user-server modification.


## 2.14.0+17 — R4 Linux playback stability (development, unpublished)

- Fixed GTK numeric-locale/mpv initialization and checked Linux native handles, initialization errors and disposal ordering. Kept automatic decoding and Windows/Android platform behavior.
- Enabled the actual system-libmpv video renderer; embedded relocatable plugin RPATH and excluded the unused optional Android JNI bridge from Linux. Corrected canonical video-codec diagnostics.
- Verified native DEB in Ubuntu 24.04: 52 playback regressions, 4 packaging tests, zero analyzer errors/warnings, actual movie/episode/live playback with rendered frames, non-silent audio, switching, repeated/early disposal and graceful failure. Synthetic data survived package lifecycle checks. Mint/provider/physical-GPU acceptance remains pending.
- Preserved R3 rollback and version 2.14.0+17. Native Linux is BSTV-only; future normal release outputs total five across the editions. No official publication, production merge, Windows/Android rebuild or user-server operation.

## 2.14.0+17 — Adaptive Experience Update, R3 (development, unpublished)

- Compiled native Ubuntu 24.04 amd64 release and generated a DEB installer with verified metadata, native dependencies, approved artwork, notices and SHA-256.
- Passed 52 focused Flutter regressions and 4 packaging tests; analysis has zero errors/warnings (existing informational notices remain). Fresh-container install, synthetic upgrade/reinstall, non-root window startup and data-preserving removal passed. Mint desktop/playback/keyring/updater acceptance remains pending.
- Corrected the universal-flavor bundle path and immutable action requirements. Added a PowerShell 5.1 development dispatch/retrieval workflow; only standard Ubuntu runners and one-day artifacts. No paid usage or billing changes, official release, production source merge, Windows/Android rebuild or server/TV operation.

This document records BattleStation TV releases separately from the original IPTVMac project.

## Version 2.5.0 - Build 8

### Automatic Update System

Release status: Prepared for publication.

### Added

- Integrated GitHub-based update checking.
- Dedicated update management interface.
- Release information and version comparison.
- Update download workflow.
- Downloaded package checksum verification.
- Platform-specific update installation handling.
- Update notification and preference controls.

### Platform Distribution

- Windows x64 installer.
- Android ARM64 and x86-64 APK.
- SHA-256 package checksum files.

### Security and Distribution

- Android release signing.
- Application-specific package identity.
- Separate update package identification.
- Preservation of original GPLv3 attribution and licensing.

### Known Limitations

- Public automatic update installation requires end-to-end verification.
- Windows installation packages are not currently digitally signed.
- Android TV and Google TV compatibility may vary by device.
- Some older operating system configurations require further testing.
- Complete regression testing remains in progress.

## Earlier Versions

Earlier development versions are retained in the local project development history.

Historical release information will be added after verification against the original in-application release notes.

## Planned Updates

Future releases may include:

- Mobile navigation improvements
- Expanded demonstration functionality
- External storage management
- Additional interface improvements

Planned functionality is not a guarantee of availability in version 2.5.0.