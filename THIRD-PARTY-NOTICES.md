# Third-party notices

## Synapse

`vendor/synapse` is the Ararat Synapse TCP/IP library by Lukas Gebauer and contributors.
It is distributed under the following BSD-style license (also in `vendor/synapse/README.md`):

> **Copyright (c)1999-2024, Lukas Gebauer**
> **All rights reserved.**
>
> Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met:
>
> * Redistributions of source code must retain the above copyright notice, this list of conditions and the following disclaimer.
> * Redistributions in binary form must reproduce the above copyright notice, this list of conditions and the following disclaimer in the documentation and/or other materials provided with the distribution.
> * Neither the name of Lukas Gebauer nor the names of its contributors may be used to endorse or promote products derived from this software without specific prior written permission.
>
> THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE REGENTS OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

The project's local copy contains a one-line type-width correction in
`ssl_openssl3_lib.pas` (`X509GmtimeAdj` argument changed from a 32-bit integer to
`NativeInt`) so OpenSSL 3 certificate generation works on 64-bit platforms.

## Free Pascal / Lazarus LCL

The binary statically links parts of Free Pascal and the Lazarus Component Library.
Free Pascal and Lazarus are distributed under the modified GNU Library General Public License
with the Free Pascal/Lazarus linking exception. See the Free Pascal and Lazarus distributions
for the full license texts (for example `COPYING.FPC`, `COPYING.LCL`, and the Lazarus license
files). Your own copy of the runtime libraries is needed to rebuild the project.

## QR code generation

QR symbols are generated with `FPQRCodeGen`, part of the Free Pascal `fcl-image` package.
Its Pascal translation and additions are by Michael Van Canneyt and the Free Pascal team,
and the algorithm/implementation originate from Project Nayuki's QR Code generator library:

> QR Code generator library (C language)
> Copyright (c) Project Nayuki. (MIT License)
> https://www.nayuki.io/page/qr-code-generator-library

See the header of `fpqrcodegen.pp` in the Free Pascal source distribution and the Free Pascal
licensing terms for details.

## OpenSSL

FTPS support loads OpenSSL 3 shared libraries at runtime. OpenSSL 3 is distributed under the
Apache License 2.0. The Windows build bundles the unmodified OpenSSL 3.5.10 x64 runtime
libraries `libcrypto-3-x64.dll` and `libssl-3-x64.dll` in `vendor/openssl/win64`; their
license is in `vendor/openssl/win64/LICENSE.txt` and is installed as
`licenses\OpenSSL-LICENSE.txt`. On Linux, install OpenSSL 3 runtime libraries separately.

## OpenSSL dynamic loading

Synapse's `ssl_openssl3.pas`/`ssl_openssl3_lib.pas` support loaded OpenSSL 3 libraries. The
vendor license above covers the Synapse wrapper; OpenSSL's own license applies to OpenSSL.
