# BattleStation TV Build 17 R5 Linux verification

Date: December 2, 2026 (America/Chicago). Development correction; version **2.14.0+17** unchanged.

**Ubuntu installed-application acceptance: PASS. Physical Mint/provider acceptance: NOT TESTED.**

- Installer: `BattleStation-TV-2.14.0-Build17-R5-Linux-amd64.deb` (amd64; DEB version 2.14.0-17).
- SHA-256: `ac7d49cc38b56eff5f8dbc67474f9062d29e2a84062be7d2e17f6bd119bf0638`.
- Tested source: `1b93ac381e7f7bf7bee7171ca8a40b3ecf24aeec` on `codex/build17-r5-linux`.
- [Successful workflow 47013055471](https://github.com/badbubba-10000/BattleStation-TV/actions/runs/47013055471).
- Installer and its `.deb.sha256` are directly on the Windows Desktop. R3/R4 rollback files are preserved.

## Corrections

- Retained all R4 locale, native-handle, real-renderer, bundle-relative RPATH and no-JNI fixes.
- Linux uses maintained OS certificate roots with TLS verification enabled. Windows/Android CA setup and automatic hardware-decoding preferences remain unchanged.
- Validated per-request headers are applied on initial playback and replacement; default native User-Agent is preserved. No provider-specific spoofing, credentials or new global header-settings UI.
- Added fixed, sanitized failure classifications, decoded dimensions and explicit live-only retry labels. An allocated initial 1x1 texture is not presented as a decoded frame.
- Failed-open EOF no longer bypasses pending native classification. Unclassified Linux HTTP(S) failures receive a maximum-five-second follow-up range request with the native User-Agent/request headers. No response body is consumed or retained; the connection closes immediately. Diagnostics label this **follow-up transport check**. A successful check does not invent a native failure cause. This check runs only after failed opening, not successful playback.

mpv 0.37 omits some HTTP statuses from ordinary errors. Its FFmpeg logging has one global player owner, so retiring/overlapping player contexts make per-player response traces unreliable. Temporary detailed-tracing experiments did not resolve this and were removed; final playback does not retain raw protocol traces. The follow-up result corroborates transport conditions and is not proof of the exact original native error.

## Actual verification

| Check | Result |
|---|---|
| Focused Flutter suite against delivered source | PASS: 68 tests |
| Packaging/workflow tests | PASS: 4 tests |
| Static analysis | PASS: 0 errors, 0 warnings; 261 informational notices |
| Native release and installed dependency resolution | PASS: direct plugin ldd resolves bundled Flutter without LD_LIBRARY_PATH; no missing libraries |
| Base installed movie, episode, Live TV, repeat/early disposal and graceful failure | PASS: 7 native cases |
| HTTP MP4/MKV/MPEG-TS/HLS; HTTPS MP4/HLS | PASS: rendered frames, AAC and advancing position |
| Relative HTTP and HTTP-to-HTTPS redirects | PASS |
| Required synthetic User-Agent/Referer | PASS |
| Xtream movie/series/live paths with synthetic special characters | PASS |
| Interrupted transfer and transient 503 | PASS: reopen/recovery; transient 503 observed one controller retry |
| HTTP 401/403/404 | PASS: classified status; zero automatic retries |
| Persistent HTTP 503 | PASS: three retries, terminal failure without crash |
| Trusted and untrusted TLS | PASS: trusted playback; untrusted certificate rejected, zero retries |
| DNS failure and connection timeout | PASS: safe distinct classifications |
| Public authorized W3C/Blender Sintel HTTPS media | PASS: real native playback, rendered frame, AAC and position advancement |
| Network matrix total | PASS: 22 cases including public media |
| Audio output | PASS: non-silent decoded PCM captured from isolated PulseAudio monitor |
| Package upgrade/reinstall/removal | PASS: synthetic app data preserved; normal-user startup |
| Representative X11 arrows/Enter/Escape | PASS: reported key-state assertion not reproduced |
| Real Mint IPTV, physical speakers, AMD VA-API, keyboard assertion | NOT TESTED for R5 |
| Windows/Android builds and GET ETV Linux | NOT TESTED; deliberately not run |

CI used free standard Ubuntu 24.04 hosted runners and a disposable runtime-only container, Xvfb/llvmpipe and synthetic local media. CI has no physical AMD GPU. Automatic decoding remains enabled normally; explicit software cases are QA-only. No claim of physical hardware acceptance follows from these results.

## Rendering and remaining acceptance

The plugin requires a current Flutter EGL context on its callback thread. A separate successful system EGL probe does not prove that context exists there. The existing software rendering fallback produced real frames despite the EGL warning. No Impeller, GPU-driver or decoder downgrade was imposed. The exact physical Impeller/AMD/VA-API behavior and reported Mint `update_pressing_state` assertion remain unverified.

**The original private IPTV provider failure is not yet proven resolved.** Retest movie, episode and channel playback on Mint; if opening still fails, share only the sanitized diagnostic fields, including whether evidence is native or a follow-up check. Do not share source URLs, credentials or tokens.

## Install and rollback

Close BattleStation TV before replacing binaries. Put the DEB and matching checksum together, verify, then explicitly reinstall because R4/R5 share the same package version:

```bash
sha256sum -c BattleStation-TV-2.14.0-Build17-R5-Linux-amd64.deb.sha256
sudo apt install --reinstall ./BattleStation-TV-2.14.0-Build17-R5-Linux-amd64.deb
```

These commands do not reset application preferences or accounts. Preserve existing data and R4 installer. Rollback uses the same `apt install --reinstall` command with `BattleStation-TV-2.14.0-Build17-R4-Linux-amd64.deb`.

R4 checksum: `2c438e89e6d484b95462e2eac5464e3a408f1ef1d139d007c552234cbbc2a717`.
R3 checksum: `fb102f6ad34891b31672eb23be172ae002480befee69d9e195a27cd92b686132`.
Both were independently checked unchanged this batch.

## Development record

Earlier runs 47007566964 and 47009146487 failed HTTP classification; 47010333172 reused an existing artifact for diagnosis; 47011448845 was canceled; 47011522558 showed detailed tracing still failed per-player classification. They are not acceptance results for this delivered artifact. Logs and verified source/rollback manifests are retained in `development/build17-r5-20261202`.

The authoritative 463-ID workbook remains absent at its recorded Desktop path. Reconciliation is queued in `ROADMAP-RESULTS.json`; IDs, historical statuses and authority checksum were not replaced or fabricated.

No GET ETV Linux compilation/testing, official release, production merge, paid-usage change, version increment, Windows/Android rebuild, Build 18 work or user Linux-machine modification occurred. Linux remains exclusive to BattleStation TV.
