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
