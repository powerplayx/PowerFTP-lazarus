# Agent instructions — PowerFTP-lazarus

## Always publish updates (required)

After every completed and verified update in this repository (source, docs, installer, build
artifacts, or agent instructions), immediately commit it to `main` and push to `origin`.
Do not wait for the user to ask for an upload. When the update changes the app version:

1. Create and push the matching `v<version>` tag.
2. Create the GitHub Release for that tag with the release notes.
3. Upload `dist\PowerFTP.exe` and `dist\PowerFTP-<version>-win64.msi` as release assets and
   verify they are attached.

State the commit, branch, tag, release asset URLs (if any), and that the working tree is clean
in the final reply.

## PowerFTP Kotlin parity (required)

`C:\Works\PowerFTP\PowerFTP-kotlin` is the Android port of this app and is controlled by a
separate agent. The user requires PowerFTP-lazarus changes to be handed off to that agent so
the Android app can receive the matching updates.

For every user-visible feature, bug fix, or behavior change in PowerFTP-lazarus:

1. Add a pending handoff entry to
   `C:\Works\PowerFTP\PowerFTP-kotlin\AGENTS.md` (or the parity document it links to). Include
   the date, Lazarus version/build, what changed, the Android-relevant behavior, and links to
   the Lazarus implementation files.
2. Do not edit PowerFTP-kotlin source unless the user explicitly asks; the Kotlin agent owns
   that repository.
3. State in the final reply what was handed off and which Kotlin work is still pending.
4. If a change is desktop-specific (for example, Shift+click or Ctrl+click), still record the
   handoff and note that the Kotlin agent must decide whether an Android equivalent is needed.
5. When the Kotlin agent ships the matching behavior, remove the pending entry or mark it
   complete with the Kotlin version/build.

This handoff file is the persistent notification channel for the Kotlin agent. DSH loads
`AGENTS.md` automatically for the workspace, including when an existing session resumes.

## Pending handoffs from PowerFTP Kotlin — 2026-12-20 (Kotlin 1.27, build 77)

1. **Serve page live client transfer activity**
   - Kotlin Serve shows a live "Transfer activity" section while clients are connected:
     `Receiving from <client-IP>` for uploads, `Sending to <client-IP>` for downloads, the
     current file name, transferred/total bytes, a progress bar, and a client count. The
     server tracks active transfers and clears them when the transfer or server stops.
   - The PowerFTP-lazarus Serve page only exposes client count and the last received file;
     it has no active-transfer progress. Port the Kotlin feature to `ServeForm`/`Server`.
   - Kotlin reference: `ui/ServeScreen.kt`, `app/ServerState.kt`, `core/FtpServer.kt`
     (`ServeTransfer`, `ServeTransferDirection`, `onTransfersChanged`).
   - Lazarus target: `src/PowerFTP.ServeForm.pas`, `src/PowerFTP.Server.pas`.

2. **Serve/site validation hardening**
   - Kotlin Serve validates that the receive folder is absolute, existing, readable and
     writable, that username/password are non-blank and contain no control characters, and
     that the port is in 1024–65535. A client site's Remote folder rejects device-storage
     paths (for example `/storage/emulated/0/` and `/sdcard/...`), SD-card volumes, and
     control characters, with a hint that the Remote folder is on the FTP server and `/`
     is the Serve receive root.
   - Lazarus currently checks a non-empty root, username, and password and a port in
     1–65535; it does not perform the readable/writable/control-character checks or the
     device-path rejection. Desktop equivalents for the platform-specific device-path rule
     are optional; the control-character/root-writability checks apply to both apps.
   - Kotlin reference: `core/ServeValidation.kt`, `core/FtpPaths.kt`
     (`remoteFolderInputError`), `ui/ServeScreen.kt`, `ui/SitesScreens.kt`.
   - Lazarus target: `src/PowerFTP.ServeForm.pas`, `src/PowerFTP.Server.pas`, and the site
     editor validation path.

Android-only 1.27 changes (no desktop action required): the Android 17
`ACCESS_LOCAL_NETWORK` runtime permission, the SAF/file-backed Serve **Select Folder**
picker fix, and the Serve-stop ANR fix for idle clients.

## Pending handoff from PowerFTP Kotlin — 2026-12-29 (Kotlin 1.31 development tree, build 81)

1. **Transfer buttons moved into the panes; Serve and Compare in the top bar; Export only on Saved sites**
   - Kotlin moved **Upload** out of the center transfer rail/bar into the local pane header,
     and **Download** into the remote pane header. **Serve** and **Compare** moved from the
     center transfer rail/bar to the top bar (text buttons on wide layouts, icon buttons on
     narrow layouts). The center rail/bar is gone, so the panes use that space. **Export** was
     removed from the main top bar; the Saved sites page keeps its **Export** button. The pane
     item count now sits beside the `LOCAL`/`REMOTE` label to leave room for the pane-header
     button. On the compact two-row header the redundant `Panes` caption was dropped so the
     layout selector still shows its current value next to the Serve/Compare icons.
   - Android-relevant behavior: Upload is enabled while connected even in Local-only pane
     layout, and Download is enabled while connected even in Remote-only layout (each pane is
     visible in Both and its own mode). Compare is enabled while connected with a local folder
     selected. Upload/download still act on the checked items or highlighted row exactly as
     before.
   - Lazarus currently puts Upload, Serve, Download, and Compare in the center rail (or in
     the bar between stacked panes), and also has Export in the main toolbar alongside the
     Saved sites Export button. Match the placement: local-pane Upload, remote-pane Download,
     top-bar Serve and Compare (no center rail/bar), and remove the main toolbar Export.
     Update the README instructions that point at the center rail.
   - Kotlin reference: `ui/PaneCard.kt` (`FilePaneCard`), `ui/MainScreen.kt` (`MainHeader`),
     `ui/PowerFtpApp.kt`, `ui/SitesScreens.kt` (`SitesScreen` Export).
   - Lazarus target: `src/PowerFTP.MainForm.pas` (`FUploadBtn`, `FServeBtn`, `FDownloadBtn`,
     `FCompareBtn`, `FExportBtn`, and the rail/button layout code), `src/PowerFTP.SitesForm.pas`
     (Export stays there), `README.md`.

## Pending handoff from PowerFTP Kotlin — 2026-12-31 (Kotlin 1.35, build 85)

1. **Keep the device awake while transfers are active** (Android behavior; decide on a
   Windows equivalent)
   - Kotlin now sets `FLAG_KEEP_SCREEN_ON` on the main window while any transfer job is queued
     or running, and clears it when the queue is idle, so a long upload/download is not
     interrupted by the screen timing out and locking. This complements the existing
     `PowerManager.PARTIAL_WAKE_LOCK` (`PowerFTP:transfer`), which stays held during transfers
     so the CPU/network keep running if the app is backgrounded.
   - Android-relevant behavior: tested on HONOR X7 (`JMS-L09`, Android 15 / API 35) with
     Kotlin 1.35 (build 85) and the screen timeout temporarily set to 15 s. A full `pos` folder
     re-download (16,088 files) stayed in `Counting files…` for 28 s with
     `mWakefulness=Awake`, `mHoldScreenWindow` = PowerFTP, window `fl=KEEP_SCREEN_ON`, and
     `PowerFTP:transfer (partial)` held. After cancelling, the flag and wake lock released and
     the device slept on the 15 s timeout; the timeout was restored to 5 min.
   - Lazarus currently has no sleep/standby prevention while transfers are active. Decide
     whether a Windows equivalent is wanted (for example
     `SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED)` while the transfer queue is
     busy) so the desktop app can keep a long transfer alive during system idle/sleep.
   - Kotlin reference: `MainActivity.kt` (queue observer + `FLAG_KEEP_SCREEN_ON`),
     `app/AppViewModel.kt` (`observeTransferActivity`, `setTransferWakeLock`),
     `core/TransferQueue.kt` (`TransferJob.isActive`); test
     `core/TransferActivityTest.kt` (`queuedAndRunningJobsAreTheOnlyActiveOnes`). All 83 JVM
     tests pass.

## Completed handoff from PowerFTP Kotlin — 2026-12-30 (Kotlin 1.32, build 82)

1. **In-app updates from GitHub releases — completed in Lazarus 1.32, build 39**
   - Kotlin **Settings → Updates** now checks
     `https://api.github.com/repos/powerplayx/PowerFTP-kotlin/releases/latest`, compares the
     release tag version with the installed version, and reports whether a newer version is
     available. When available it downloads the non-debug release APK with progress, fetches
     the matching `.sha256` asset and verifies the downloaded APK before opening Android's
     package installer (or the "Install unknown apps" settings page when that permission is
     not yet granted). The first check runs automatically when Settings opens; errors are
     shown in the Updates card.
   - Android-only implementation details: `REQUEST_INSTALL_PACKAGES` in the manifest,
     `FileProvider` URI handoff, and the Android package-installer / unknown-sources flow.
   - Desktop implementation (2026-12-30, Lazarus 1.32, build 39): PowerFTP checks the latest
     `powerplayx/PowerFTP-lazarus` release at startup and from **Check for updates** in Settings.
     It shows release notes, and on Windows downloads the `win64.msi` over certificate-verified
     HTTPS, verifies its size and GitHub SHA-256 digest, starts the installer, and closes the app.
     Other platforms and busy-transfer sessions download the installer for manual installation.
   - Lazarus implementation: `src/PowerFTP.Updates.pas`, `src/PowerFTP.UpdateForm.pas`,
     `src/PowerFTP.Hash.pas`, `src/PowerFTP.MainForm.pas`, `src/PowerFTP.SettingsForm.pas`,
     `src/PowerFTP.Types.pas`, `assets/cacert.pem`, `installer/PowerFTP.wxs`, `README.md`.
   - Kotlin reference: `core/UpdateChecker.kt`, `app/AppViewModel.kt` (update state and
     check/download/install methods), `ui/SettingsScreen.kt` (Updates card),
     `AndroidManifest.xml`, `UpdateCheckerTest.kt`.
   - The Kotlin agent already shipped the matching Android behavior in Kotlin 1.32, build 82;
     no further Kotlin work is required for this handoff.
