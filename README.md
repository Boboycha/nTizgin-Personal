# nTizgin Personal

nTizgin Personal is the offline desktop edition of nTizgin for managing SSH
servers, terminal sessions, SFTP transfers and reusable scripts.

## Build requirements

- Delphi 13.2 Florence
- Ararat Synapse sources containing `blcksock.pas` and `synsock.pas`
- [nbDevopsCockpit](https://github.com/Boboycha/nbDevopsCockpit)
- [nbFmxDocking](https://github.com/Boboycha/nbFmxDocking)
- [UniListView](https://github.com/Boboycha/UniListView)
- [AelitaWebView](https://github.com/Boboycha/AelitaWebView)

Clone the five repositories into the same parent directory, then build
`Project/src/nTizgin.dproj` for Win64 or Linux64. Set the `SYNAPSE_ROOT`
environment variable or pass `/p:SYNAPSE_ROOT=C:\path\to\synapse` to MSBuild.

The built-in browser uses WebView2 on Windows and WebKitGTK 4.1 on Linux.
Supply the x64 WebView2Loader.dll alongside the Windows executable.
Linux builds enable per-site rendering settings when the SDK includes
Aelita.WebView.Rendering and TAelitaWebView.ConfigureRendering. With older
SDKs, browsing and history still work with standard rendering.

The source build does not bundle SQLCipher. To copy a compatible runtime
library into the output directory, pass its path as
`/p:SQLCIPHER_LIBRARY=C:\path\to\sqlite3.dll`. The library must provide the
SQLCipher API expected by FireDAC; a plain SQLite library is not sufficient.

This generated source snapshot contains only the Personal edition. Corporate
integrations and private deployment material are not part of this repository.

## License

Original nTizgin Personal source code is licensed under the Mozilla Public
License 2.0. See `LICENSE`. Dependencies and runtime libraries retain their
own licenses; see `THIRD_PARTY_NOTICES.md`.
