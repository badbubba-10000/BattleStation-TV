# BattleStation TV - Adaptive Experience Update

Version **2.14.0**, Build **17** - **Beta prerelease**.

## Downloads

| Platform | Channel | Download |
|---|---|---|
| Windows x64 | Beta | [BattleStation-TV-2.14.0-Build-17-Setup.exe](https://github.com/badbubba-10000/BattleStation-TV/releases/download/v2.14.0+17/BattleStation-TV-2.14.0-Build-17-Setup.exe) |
| Android universal | Beta | [BattleStation-TV-2.14.0-Build-17.apk](https://github.com/badbubba-10000/BattleStation-TV/releases/download/v2.14.0+17/BattleStation-TV-2.14.0-Build-17.apk) |
| Linux AMD64 | Early Beta | [BattleStation-TV-2.14.0-Build-17-Linux-amd64.deb](https://github.com/badbubba-10000/BattleStation-TV/releases/download/v2.14.0+17/BattleStation-TV-2.14.0-Build-17-Linux-amd64.deb) |

[Checksums](https://github.com/badbubba-10000/BattleStation-TV/releases/download/v2.14.0+17/SHA256SUMS.txt) | [Corresponding source](https://github.com/badbubba-10000/BattleStation-TV/releases/download/v2.14.0+17/BattleStation-TV-2.14.0-Build-17-Corresponding-Source.zip)

## Changes

- Responsive interface and device-specific appearance controls.
- Search artwork and mobile playback control improvements.
- Expanded Demo Mode and updated Legal & Privacy notice.
- Separate Windows legal and GPL license pages.

## Installation and updates

**Windows:** Download the Setup EXE, close the running application, run setup and review the legal notice and license. Back up important settings before updating.

**Android / Android TV / Google TV:** Download the universal APK from this repository. On compatible devices, allow installation from the trusted app used to open the APK. Install over the existing signed application if compatible; do not uninstall first without a backup.

**Beta updates:** These releases are prereleases. If the app offers a beta update channel, enable it to receive beta updates; otherwise download the matching package manually. Never install the other edition as an update.

## Frequently asked questions and troubleshooting

| Question or problem | What to try |
|---|---|
| Does BattleStation TV include subscriptions or channels? | No. Supply your own authorized playlist or provider account. |
| My playlist says expired. | Verify the expiration with your IPTV provider. The app cannot renew a provider subscription. |
| My playlist is stuck syncing. | Allow large libraries time to load. If progress is frozen, close and reopen the app, then retry syncing. |
| My playlist will not load. | Check the provider URL, credentials, internet connection and provider service status. |
| One channel or movie will not play. | Try another stream. If only one fails, ask your provider about that stream. |
| Playback buffers. | Check the network, try another stream and restart the app. |
| TV guide is empty. | Refresh the EPG and confirm your provider supplies guide data. |
| Artwork is missing. | Refresh the library and check metadata settings and network access. |
| Settings are not syncing. | Check your sync account, connection and selected sync options. |
| APK will not install. | Check device compatibility, storage, package signature and permission to install from the trusted source. |
| How do I report a problem? | Include version, platform, steps to reproduce and sanitized diagnostics. Never post passwords, tokens or playlist URLs containing credentials. |
| Is this a finished release? | No. It is beta software; bugs and compatibility issues remain possible. |

## Privacy and licensing

Review the application Legal & Privacy notice and applicable license documents. IPTV content is not included. Back up settings before resetting data. Applicable GPL rights and third-party license terms remain unaffected. Source and checksums are linked above.

## Linux - Early Beta (BattleStation TV only)

Linux shares version 2.14.0+17 with Windows and Android, but its native implementation is at an earlier beta stage. The AMD64 DEB was installed on Linux Mint 22.1 and Lubuntu 26.10; movie video was verified on Mint and audio on Lubuntu. Other distributions, devices and playback scenarios require further testing.

Install the downloaded DEB with a compatible package manager, or from a terminal in the download directory run:

    sudo apt install ./BattleStation-TV-2.14.0-Build-17-Linux-amd64.deb

If the interface is clipped in VMware, a temporary diagnostic workaround is to launch from a graphical desktop terminal with:

    GDK_SCALE=1 GDK_DPI_SCALE=1 LIBGL_ALWAYS_SOFTWARE=1 battlestation-tv

This is not a permanent graphics fix. For missing audio, check the system output device and volume. For dependencies, use the package manager rather than installing random libraries. Report the distribution, architecture and graphics environment with sanitized diagnostics.
