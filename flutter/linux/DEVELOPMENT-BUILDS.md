# Linux development builds and retrieval

The PowerShell 5.1 script `Invoke-LinuxDevelopmentBuild.ps1` dispatches already-reviewed source on an isolated `codex/` branch. It does not push source, merge production branches, publish releases, alter budgets, or access the Linux server.

Before each future build, update the app version and Linux test expectations through the normal development process, review the source, and push the isolated development branch. Verify included Actions allowance and a blocking $0 paid-usage budget. The script requires the explicit `-FreeUsageConfirmed` switch for that check; it cannot read private billing allowance through the existing CLI token. Never supply that switch without checking.

```powershell
& '.\Invoke-LinuxDevelopmentBuild.ps1' -Edition Both -Ref 'codex/build17-r3-linux' -FreeUsageConfirmed
```

Use `-Edition BSTV` or `-Edition GET` to build just one edition. Source privacy is checked before dispatch. The workflow uses only standard `ubuntu-24.04`, bounded job timeouts, one-day installer artifact retention, and read-only repository permissions. It installs a pinned Flutter SDK directly and pins every GitHub action to an immutable commit.

The script monitors both required jobs: native build/package generation and fresh-container installation/startup/lifecycle verification. It stops on any failure, including billing restrictions. Inspect the reported Actions URL before trying again. Do not increase spending limits. Use the same existing run ID to retrieve a successful build without compiling again:

```powershell
& '.\Invoke-LinuxDevelopmentBuild.ps1' -Edition BSTV -ExistingBSTVRun 46935511224 -FreeUsageConfirmed
& '.\Invoke-LinuxDevelopmentBuild.ps1' -Edition GET -ExistingGETRun 46935512898 -FreeUsageConfirmed
```

Run IDs above identify the initial R3 native attempts; use the final successful IDs in the implementation record if corrective runs were needed. Artifacts expire after one day. Downloads go to the Windows Desktop under `TV-Apps-Linux-Development\EDITION-RUNID`. Existing output folders are preserved. Each DEB checksum is verified before success is reported, and job evidence is saved as `BUILD-VERIFICATION.json`.

This workflow complements existing local Windows EXE/installer and Android APK build procedures; it does not execute or replace them. Linux packages contain native Linux binaries, approved artwork, application assets and notices. Runtime system dependencies are declared in DEB metadata and resolved by the graphical package installer. Initial Linux installation can require internet access for missing distribution packages. This is not a claim of an offline self-contained Linux installer.

Automated startup under Xvfb with synthetic data establishes native window startup and package lifecycle behavior only. It does not establish Linux Mint desktop integration, real IPTV playback, keyring operation, graphical updater handoff, or physical-device acceptance. Those remain separate manual checks on the user's Mint computer.
