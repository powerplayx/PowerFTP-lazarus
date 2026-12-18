# OpenSSL 3 Windows runtime

This directory contains the unmodified OpenSSL 3.5.10 x64 runtime libraries used by
the Windows build of PowerFTP. Synapse loads `libcrypto-3-x64.dll` and
`libssl-3-x64.dll` by name at runtime.

- Upstream: OpenSSL 3.5 LTS, <https://www.openssl.org/>
- Windows binaries: Shining Light Productions, "Win64 OpenSSL Light 3.5.10",
  <https://slproweb.com/products/Win32OpenSSL.html>
- Installer SHA-256: `9b0da8eeb0f8f7714060559271ebdec4e8576d89619659d0b721522c4311f6c3`
- `libcrypto-3-x64.dll` SHA-256: `1c96760ff05effdaf2d883221a73b4642c74c57216367cdec67a862000b19bf1`
- `libssl-3-x64.dll` SHA-256: `dfef0cf3fe598451ddeabe8b26c7131e1cc017223be4c1c5b49456a06bf48b0a`

OpenSSL is distributed under the Apache License 2.0. See `win64/LICENSE.txt`.
