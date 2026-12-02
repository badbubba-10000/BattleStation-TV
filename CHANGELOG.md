# BattleStation TV Changelog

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