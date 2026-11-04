# nTizgin icon package

Contents:
- ntizgin.ico — multi-resolution Windows application icon.
- ntizgin-16.png ... ntizgin-1024.png — PNG sizes for Delphi/FMX and packaging.
- linux-hicolor/ — ready-made Linux hicolor icon tree.
- ntizgin.desktop — sample desktop launcher.

Delphi / Windows:
Project -> Options -> Application -> Icons -> use ntizgin.ico.

FMX TImage:
Add the PNG variants to MultiResBitmap as needed.

Linux RPM:
Install linux-hicolor/<SIZE>x<SIZE>/apps/ntizgin.png under:
  /usr/share/icons/hicolor/<SIZE>x<SIZE>/apps/ntizgin.png

Install ntizgin.desktop under:
  /usr/share/applications/ntizgin.desktop
