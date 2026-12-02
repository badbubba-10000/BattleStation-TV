# Native Linux DEB â€” Build 17 R2

Version **2.14.0+17**, Adaptive Experience Update. The only current Linux distribution target is a native amd64 DEB for Ubuntu 24.04 LTS and Linux Mint 22.x. Native build/install verification is pending authorized CI execution; a working package is not claimed yet.

## End-user experience

Download the appropriate DEB, double-click it, choose the graphical Package Installer, click Install and authenticate there if requested. Launch from the application menu as your normal user. Flutter, Dart, compilers, Docker, Wine and source builds are not required. The package manager resolves runtime dependencies normally; network access may be needed.

If no local-DEB handler is registered, use Files â†’ Open With â†’ Package Installer, or obtain a graphical DEB handler through the distribution Software Manager. The application never silently runs sudo or privileged package commands.

Normal package upgrades/removal preserve user data, credentials, themes and media. The DEB owns its /opt bundle, launcher, icon, menu entry and notices; it installs no destructive maintainer scripts. Secure storage uses the existing edition-specific libsecret keyring namespace, without plaintext fallback. An unlocked desktop Secret Service provider is required; GNOME Keyring is recommended for the target desktops.

## Automated compilation

The repository's locally prepared `.github/workflows/linux-deb.yml` uses manual dispatch and standard Ubuntu 24.04 x86-64 runners, verified Flutter 3.47.7, dependency resolution, analysis, focused tests, native compilation, DEB staging, runtime dependency checks and SHA-256 files. The workflow is JSON-compatible YAML, so its structure can also be validated with Python's standard library.

The full Flutter bundle is placed under /opt in an edition-specific directory. dpkg-shlibdeps computes linked runtime requirements; dynamically loaded libmpv is declared explicitly. Package architecture is amd64; Debian control version is 2.14.0-17. Root ownership and normal 0755/0644 permissions are applied during staging. The launcher refuses normal execution as root.

A fresh Ubuntu runtime-only CI container tests a synthetic prior package revision upgrade, reinstall, non-root visible-window startup, libmpv loading and removal while preserving synthetic XDG sentinels. No SDK/compiler is installed in that container. This does not establish provider playback, real account migration, keyring acceptance, simultaneous edition coexistence or Linux Mint acceptance. Never run `test-installed.sh` on an existing machine; it is guarded for disposable CI containers only.

Artifacts contain only the DEB and checksum files, retained for one day. GET ETV's workflow requires its private repository. There are no push/tag/release steps, private key inputs or source archives in artifacts. Existing AppImage tooling remains internal and is not emitted or selected by R2.

## Exact next authorization required

1. Review and authorize pushing the required R1/R2 source to development branches in the existing repositories, and registering the reviewed manual workflow on each default branch. GitHub requires default-branch registration for workflow_dispatch. Keep GET ETV development private.
2. The owner must verify included Actions quota and block paid overages in account billing. Standard private runners can incur charges after the free allowance; the workflow confirmation checkbox cannot enforce billing. No billing setting was changed here.
3. Supply an approved public `Name <email>` DEB maintainer identity and authorize manual workflow dispatch. Private Git email is never copied automatically.
4. Review both build and clean-install job results, then download the development artifacts. No official release is authorized.

Neither the personal Linux server nor existing containers are used. No SSH, WSL, VM, APT repository or host service modification is needed. Later ordinary installation testing on the Linux Mint computer requires separate authorization.

## Linux updates

Asset names are edition-specific `PREFIX-2.14.0-Build17-Linux-amd64.deb` with mandatory .sha256 companions. Existing version/build comparison, download progress/cancellation and SHA-256 checks remain. Before handoff, read-only dpkg-deb inspection verifies package identity/version/amd64 architecture.

Downloading alone never opens an installer. Explicit approval requests the desktop package installer; close the app before confirming Install there. Handoff is not installation success. If no handler opens, the verified file and path remain available with GUI fallback instructions. No playback stop, appearance reset or privileged command occurs at Linux handoff. Existing optional Windows/Android appearance-update resets remain unchanged.

Preserve all GPL and third-party corresponding-source obligations before any eventual public distribution. Native dependencies supplied by the distribution retain their own notices; project/Flutter/plugin notices remain in the DEB.

References: [Debian dependency calculation](https://manpages.debian.org/bookworm/dpkg-dev/dpkg-shlibdeps.1.en.html), [Actions billing](https://docs.github.com/en/actions/concepts/billing-and-usage), [manual workflow registration](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow).


## R3 verification

Native Linux amd64 compilation, DEB generation, 52 Flutter regressions, four packaging tests and fresh Ubuntu container lifecycle/non-root window startup passed. Source remains on `codex/build17-r3-linux`; only guarded manual workflow registration is on main. Windows/Android were not rebuilt. Mint desktop, real provider playback, keyring and graphical update handoff remain unverified. See `DEVELOPMENT-BUILDS.md` for future dispatch/retrieval.
