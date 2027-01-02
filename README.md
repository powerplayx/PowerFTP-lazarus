# PowerFTP (Lazarus / Free Pascal)

A native Lazarus implementation of the PowerFTP dual-pane FTP/FTPS client (feature baseline v0.9.3).
It is an independent reimplementation: the original C#/.NET WinForms source was used for
behavior and screenshots, but none of its source is part of this project.

![PowerFTP dark theme](docs/screenshots/main-dark.png)

| Light theme | Site manager |
| --- | --- |
| ![PowerFTP light theme](docs/screenshots/main-light.png) | ![Saved sites](docs/screenshots/sites.png) |

Settings: ![PowerFTP Settings](docs/screenshots/settings.png)

## Features

- **Dual panes** with local and remote file lists. Wide windows show the panes side by side;
  narrow or portrait windows stack the remote pane above the local pane and turn the transfer
  rail into a horizontal bar.
- **Pane layouts** — Both, Local (local-only Explorer mode) and Remote, remembered between runs.
  Double-clicking a local-pane file opens it with its associated application in every layout.
- **FTP and explicit FTPS** through Synapse, with passive/active mode per site and optional
  certificate verification bypass. MLSD is preferred; LIST -a/LIST fall back automatically.
  Refresh reconnects automatically if the server has dropped the idle browsing connection.
  Dropped or timed-out passive data connections are retried with fresh PASV/EPSV connections,
  and failures report the socket error and endpoint.
- **Saved sites** with name, host, protocol, port, username/password, remote/local start folders,
  passive mode and certificate-trust preference. The site manager can create, edit, duplicate,
  delete, import and export sites. The editor includes a live connection test.
- **Encrypted site and Serve passwords** using the cross-platform substitute described under
  [Data and security](#data-and-security).
- **Transfer queue** with up to two concurrent transfers, reused authenticated connections for
  many small files, two parallel streams per recursive folder transfer, file percentages, folder
  finished/total counts, overwrite confirmation, cancel current transfers, retry failed transfers
  and clear finished rows. Finished files appear in their pane as each task completes, even while
  other transfers are still running. Icons in the target pane animate while their file or folder is
  being transferred, including items inside an active folder transfer. Interrupted uploads and
  downloads keep their partial data and resume from that byte offset when retried on servers
  that support `REST`; otherwise the transfer restarts.
- **Folder compare and sync** — the **Compare** button in the dual-pane view scans both folders
  recursively and lists local-only, remote-only, newer and type-conflict entries. One click can
  make the remote folder match the local folder (or the reverse), optionally deleting extra items
  at the destination. Type conflicts are skipped for manual resolution, and sync actions use the
  normal transfer queue.
- **Built-in FTP/FTPS server** for receiving files. It uses passive mode, explicit TLS by default,
  a per-start self-signed certificate, and opens a receiver QR dialog automatically. The QR payload
  is a `powerftp://receiver?...` link with the current LAN address, port, protocol, username and
  password.
- **File management** — New folder, Rename, Duplicate this and recursive Delete for both panes,
  from the pane buttons or the right-click menu. **Duplicate this** is available for a single
  file (checked or highlighted) and creates a copy named `name - Copy.ext` in the same folder.
  The local pane's context menu also has **Copy to**, **Move to**, and **Zip this** actions for
  one or more selected files or folders. Copy/Move use a folder picker and overwrite confirmation;
  Zip asks for a ZIP name, includes nested and empty folders, confirms overwrites, and can be
  cancelled promptly.
  Server-side deletion clears read-only/hidden/system attributes on Windows files and folders,
  so recursive deletes also work on received or copied nested folders.
  The built-in server also supports a server-side recursive-delete fallback for folders that
  contain hidden junctions or other entries skipped by directory listings.
  Background deletions show live progress and can be cancelled; local read-only failures are
  reported without stopping the rest.
- **Remote permissions** — set an octal permission mode on checked or highlighted remote files
  and folders. When folders are selected, an option also updates every file and folder inside
  them. Recursive runs show live progress and can be cancelled. Uses `SITE CHMOD`; the built-in
  server supports it on Unix.
- **Name filter** in each pane, with matched/total counts and actions restricted to visible rows.
  `*` and `?` wildcards are supported (e.g. `*.txt`; `*.*` matches every name). After filtering,
  Ctrl+A or the right-click menu's Select all matching checks the visible matches. Sorting,
  resizable columns, a pinned checkbox column, an extension column, remote permission and owner
  columns, and horizontal/vertical scrolling are implemented in the custom file grid. Columns
  auto-fit to the startup contents; drag any header divider to resize them. Modified times are
  displayed as `yyyy-mm-dd hh:nn:ss`.
- **Selection** by checkbox or highlighted row, with Shift+click to check every row in a range
  and Ctrl+click to toggle an item, Select all, Unselect, Reverse selection and a lazy
  local/remote folder Tree in the right-click/long-press menu (Ctrl+A, Ctrl+U, Ctrl+T).
  Clicking outside a popup menu closes it without activating the control under the pointer.
- **Properties** — right-click or press Alt+Enter on checked or highlighted items to see location,
  full path, recursive total size, total file/folder counts, modified time, and remote
  permissions/owner. Folder totals are scanned in the background with progress and Cancel.
- **Drag and drop from the desktop** — drop files/folders on the remote pane to upload or on the
  local pane to copy into the current folder, with overwrite confirmation.
- **Blue, dark and light themes**, hidden-file display, app zoom (80/100/125/150%, applied after a
  restart), a grid column-order editor in Settings shared by both panes, a 720×600 minimum
  window size, and the current app version in Settings.
- **GitHub updates** — PowerFTP checks the repository's latest stable GitHub release at startup
  (quietly unless a newer version exists) and from **Check for updates** in Settings. The update
  dialog shows the release notes. On Windows it downloads the matching `win64.msi` over
  certificate-verified HTTPS, checks its size and GitHub-published SHA-256 digest, then starts the
  installer and closes PowerFTP. If transfers are running, it downloads the installer for you to
  start after closing PowerFTP. Other platforms open the release page.
- **Export/import** of sites as portable JSON. Passwords are omitted by default and are written in
  plain text only when the caller explicitly opts in.

## Requirements

- Lazarus 4.8 or newer with the GTK3 widgetset for a Linux build, and Free Pascal 3.2.2 or newer.
- OpenSSL 3 runtime libraries available to the process (`libssl.so.3`, `libcrypto.so.3` on Linux).
  The Windows build bundles the OpenSSL 3.5.10 x64 runtime DLLs in `vendor/openssl/win64`.
- The LCL, FCL, and the FPQRCodeGen unit that ships with FPC's `fcl-image` package.
- `appimagetool` (on `PATH`, or set `APPIMAGE_TOOL`) to build the Linux AppImage.

The checked-in Linux x86-64 binary was built with a user-local Lazarus 5.0RC2 (GTK3) and
FPC 3.2.4 installation, because the distribution Lazarus package did not include the GTK3 units.
The test suite and a GUI startup smoke test pass on that build. The Windows x86-64 target has
also been built with Lazarus 4.8 / FPC 3.2.2 and smoke-tested, including FTP/FTPS round-trip and
transfer-queue checks.

## Build and run

```bash
# On this machine, the Lazarus installation with GTK3 units is at ~/Lazarus.
# Set LAZARUS_DIR to your own Lazarus installation for other machines.
LAZARUS_DIR="$HOME/Lazarus" ./build.sh

./dist/PowerFTP
```

`build.sh` invokes `lazbuild` for the GTK3 widgetset and copies the icons to `dist/assets`.
The produced binary is `dist/PowerFTP`; it can also be opened and built in the Lazarus IDE.
All forms and dialogs are constructed in Pascal at run time, so there are no `.lfm` form files.

### Linux AppImage

After building the Linux binary, package it as a single-file AppImage:

```bash
./build-appimage.sh
```

The result is `dist/PowerFTP-<version>-x86_64.AppImage`. It bundles the executable, icons, the
trusted CA bundle, a desktop entry and the license notices. The host provides GTK3 and the OpenSSL
3 runtime libraries, as for the Linux binary. If FUSE is unavailable, run the AppImage with
`--appimage-extract-and-run` or set `APPIMAGE_EXTRACT_AND_RUN=1`.

To build natively on 64-bit Windows with a Lazarus installation at `C:\Lazarus`:

```bat
build-windows.bat
```

The script uses `lazbuild --ws=win32 --os=win64 --cpu=x86_64`. Building a Windows target from
Linux requires an FPC/Lazarus cross-compiler. The script copies the icons, the trusted CA
certificate bundle, license notices and bundled OpenSSL DLLs into `dist` next to the executable.

### Windows MSI

The WiX v3 project is `installer/PowerFTP.wxs`. It builds a per-machine MSI that always installs
to `C:\Program Files\PowerFTP lazarus` (the folder is not selectable in the installer UI), adds a
Desktop shortcut plus an uninstall entry, and includes the OpenSSL 3.5.10 x64 runtime. It does not
create a Start Menu folder. The build script rejects the MSI if its default folder is ever
different. To compile the Win64 executable and then build the installer:

```bat
build-msi.bat
```

The script uses Lazarus from `%LAZARUS_DIR%` (default `C:\Lazarus`) and finds WiX Toolset v3.14
through `%WIX%`, `PATH`, or its default Program Files folder. Pass `-LazarusDir` or `-WixDir` to
override either. To package an existing `dist\PowerFTP.exe` without recompiling:

```bat
build-msi.bat -SkipBuild -WixDir "C:\Program Files (x86)\WiX Toolset v3.14\bin"
```

The result is `dist\PowerFTP-1.33-win64.msi`. Installation requires elevation. This build reports
version 1.33 (0.93 + build 40/100). The upstream feature baseline remains v0.9.3. Neither the
executable nor the MSI is code-signed, so sign both with your own certificate before public
distribution.

### Run from source / development build

Open `PowerFTP.lpi` in Lazarus, select a build mode with your platform's widgetset, and run.
The package list is LCL + FCL; Synapse is vendored in `vendor/synapse` and is added through the
project search path. No extra Lazarus packages are required.

## Quick start

1. Start the app and choose **Sites → New site…** (or the **Sites** button) to create a profile.
2. Use the site selector in the header, or the Sites manager's **Use site**, then press **Connect**.
3. Check rows or highlight one, then use **Upload** / **Download** in the center rail. Double-click
   a folder to open it; double-click a remote file to download it and a local file to open it
   with its associated application.
4. Use **Both**, **Local** or **Remote** in the header to change the pane layout.
5. Right-click or long-press a file row for selection commands and the Tree.
6. Press **Serve** in the transfer rail to run the receiver, then scan the shown QR code.
7. **Settings** (gear) controls theme, hidden files, grid column order and app zoom, and has
   **Check for updates** for the latest GitHub release. **Export** in the header and in the site
   manager creates a portable JSON file.

## Data and security

The default data directory is the per-user application config directory plus `PowerFTP`
(`~/.config/PowerFTP` on typical Linux installations; the equivalent roaming config location on
Windows). Set `POWERFTP_DATA_DIR` to override it. The directory contains `sites.json`,
`settings.json` and `credentials.key`.

Passwords and Serve passwords are encrypted before writing to disk. On Windows the original
application uses DPAPI. This cross-platform implementation uses AES-256-CBC with HMAC-SHA1 and a
48-byte key stored in `credentials.key`. This avoids writing plaintext but is not equivalent to
OS-backed credential protection: anyone who can read the data directory can also read the key.
Use OS file permissions and disk encryption for stronger protection. `Export` with
**Include passwords** deliberately writes plaintext and is warned about in the export dialog.

FTP connections without TLS send credentials and data unencrypted; use FTPS on untrusted networks.
Certificate validation is on by default and can be bypassed per site. The built-in Serve
certificate is self-signed and regenerated on each start, so FTPS clients must trust an invalid
certificate (the QR link does this). The server is intended for a trusted LAN, uses passive mode
only, and has no chroot sandbox beyond its path checks. The QR code and receiver link contain the
receiver password; treat them as secrets.

GitHub update checks and installer downloads use HTTPS with certificate and hostname
verification. The Windows build ships the curl project's Mozilla-root CA bundle as
`cacert.pem`; its source snapshot, license and digest are documented in
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md). Downloaded installers are accepted only from this
repository's GitHub release URLs, must match the release asset size, and are checked against the
asset's SHA-256 digest when GitHub publishes one.

## Benchmarks

- [CatchyOS FTP throughput comparison (2026-12-23)](docs/benchmarks/catchyos-ftp-2026-12-23/README.md)

## Tests

The repository includes headless tests that do not require a GUI:

```bash
./tests/run_tests.sh
```

They cover listing parsing (Unix, DOS, MLSD), permission parsing, receiver-link encoding, local
credential encryption, site/settings storage with export/import, local file operations, an
in-process FTP and FTPS server/client round trip including upload/download resume, and
transfer-queue upload/download trees, folder compare statuses and sync plans, plus update version
ordering, release JSON parsing and SHA-256 verification. They need a working OpenSSL 3 runtime for
the FTPS test. The test runner builds into a temporary directory and uses the local FPC
installation.

## Repository layout

| Path | Purpose |
| --- | --- |
| `src/` | All application units (Lazarus forms and controls, storage, FTP client/server, queue) |
| `PowerFTP.lpr`, `PowerFTP.lpi`, `PowerFTP.ico` | Entry point, Lazarus project, and executable icon |
| `vendor/synapse/` | Synapse networking library (BSD-style license) |
| `vendor/openssl/` | OpenSSL 3.5.10 x64 runtime DLLs and license used by the Windows build |
| `installer/` | WiX v3 MSI project and installer license text |
| `packaging/linux/` | AppRun and desktop entry used by the Linux AppImage |
| `assets/` | Application icons, trusted CA bundle and its MPL license |
| `docs/screenshots/` | Screenshots used in this README |
| `docs/benchmarks/` | Benchmark reports, charts and measurements |
| `tests/` | Headless core, server/client and queue tests |
| `dist/` | Built executables, icons, bundled license notices, the Windows MSI and the Linux AppImage |

## Upstream and scope

Behavior and appearance follow the latest GitHub release of
[powerplayx/PowerFTP-win](https://github.com/powerplayx/PowerFTP-win), **v0.9.3**. That repository
does not include a license file. This implementation does not copy its C# source; it is a
Lazarus/Free Pascal implementation of the same feature set. The upstream checkout used during
development is not included in this repository.

Known differences from the Windows release:

- Windows shell (Explorer) context-menu integration is not included.
- On a very short window, pane lists are compressed rather than placed in an outer vertical
  scroll area; the minimum window size is 720×600.
- External drag-and-drop does not draw a live target highlight; the drop itself is supported.
- The Serve TLS certificate is generated anew each time the server starts rather than persisted.
- Passwords use the cross-platform AES/HMAC store described above instead of Windows DPAPI.

## License and third-party notices

This project's original source is released under the MIT License; see [LICENSE](LICENSE) and
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md). Synapse is vendored under its BSD-style license
(see `vendor/synapse/README.md`). QR generation uses FPC's FPQRCodeGen (Nayuki QR Code generator,
MIT, as distributed with FPC/fcl-image). The Windows package bundles OpenSSL 3.5.10 x64 under the
Apache License 2.0; its license is in `vendor/openssl/win64/LICENSE.txt` and is installed as
`licenses\OpenSSL-LICENSE.txt`. The CA bundle from Mozilla's root store is under the Mozilla
Public License 2.0, installed as `licenses\MPL-2.0.txt`. The vendored `ssl_openssl3_lib.pas` has
one type-width correction so X509 time adjustment works on 64-bit Linux.

PowerFTP is an independent implementation and is not affiliated with or endorsed by the original
PowerFTP-win author.
