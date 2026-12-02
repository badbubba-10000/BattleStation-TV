# BattleStation TV R4 Linux verification

2026-12-02 | Version **2.14.0+17** | Unpublished development correction

**Installer:** `BattleStation-TV-2.14.0-Build17-R4-Linux-amd64.deb`.

**SHA-256:** `2c438e89e6d484b95462e2eac5464e3a408f1ef1d139d007c552234cbbc2a717`

| Check | Result |
|---|---|
| Native Ubuntu 24.04 amd64 build and DEB metadata/checksum | PASS |
| Source analysis | PASS: 0 errors/warnings; 251 informational notices |
| Focused playback regressions / packaging tests | PASS: 52 Flutter + 4 Python tests |
| Installed native libraries; direct video-plugin ldd without LD_LIBRARY_PATH | PASS; Flutter resolves inside /opt/battlestation-tv/lib |
| Movie playback; series next episode/resume; local HTTP Live TV and switching | PASS: actual application PlayerModel/MediaKitEngine/VideoController |
| Rendered native frames, advancing position, H.264/AAC, non-silent PulseAudio samples | PASS: 320x180 generated fixtures |
| Repeated creation/disposal, immediate disposal and graceful HTTP 404 | PASS; delayed native destruction also allowed to finish |
| Package upgrade/reinstall/removal with synthetic data preservation | PASS |
| Mint 22.1 real-provider playback, AMD GPU decoding/performance and human acceptance | NOT TESTED in R4; manual retest required |

The original unchecked-null mpv option-call sequence reproduced SIGSEGV under a non-C numeric locale. The corrected runner restores only LC_NUMERIC=C; checked initialization rejects invalid handles/options and cleans up failures. The actual Linux video renderer is now compiled against verified distro libmpv/epoxy instead of a stub. Plugin RPATH is bundle-relative; the unused optional Android JNI bridge is excluded from Linux. Linux codec diagnostics now use video-format and refresh incomplete metadata. Automatic hardware decoding remains enabled; CI auto-safe and explicit software cases both passed with software fallback. No claim of physical AMD acceleration verification is made.

**Prior failed attempts (resolved):** slow mirror/JDK setup was canceled; probe ordering and test-user XDG ownership were corrected; native dependency checks caught the plugin RPATH/unused JNI problems; actual playback caught the stub renderer and the wrong codec diagnostic property. No failed candidate was labeled verified. Final run has no failed jobs/tests.

**Evidence:** https://github.com/badbubba-10000/BattleStation-TV/actions/runs/46980067049 | tested source `28a6913f9946844df01ae0bb30b757e456db464b`. Full logs, seven native PASS markers and manifests: the local R4 verification checkpoint.

**Manual Mint review:** open the R4 DEB in Mint's package installer and choose reinstall if offered (the version intentionally stays the same). Test your provider movies, episodes and channels, sound, switching and normal closing. Check AMD decoding/performance on your hardware.

**Rollback:** the R3 installer remains at `preserved R3 development DEB`; its SHA-256 is unchanged. Reinstall that preserved DEB if needed. No user accounts/data, physical TV, Linux Mint server, Windows/Android binaries, spending settings, official releases or production branches were modified by this Linux verification. GET ETV Linux is disabled and retained only as an inactive reference.

**Roadmap:** the authoritative 463-ID workbook is absent at its recorded path. Updates are queued in ROADMAP-SYNC.md; no old workbook or fabricated checksum replaced it. Future normal output policy remains five installers: BSTV EXE/APK/DEB; GET ETV EXE/APK.
