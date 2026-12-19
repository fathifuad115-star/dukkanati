# Dependency audit
| Package | Constraint | Source of the version | Verified on pub.dev? |
|---|---|---|---|
| supabase_flutter | ^2.18.5 | legacy pubspec | NO — CI `flutter pub get` decides |
| sqflite | ^2.4.7 | legacy pubspec | NO |
| path | ^1.9.1 | legacy pubspec | NO |
| uuid | ^4.7.0 | legacy pubspec | NO |
| image_picker | ^1.2.4 | legacy pubspec | NO |
| crypto | ^3.0.8 | legacy pubspec | NO |
| pdf | ^3.13.1 | legacy pubspec | NO |
| printing | ^5.15.1 | legacy pubspec | NO |
| url_launcher | ^6.3.3 | legacy pubspec | NO |
| flutter_lints | ^6.0.0 | legacy pubspec | NO |
| flutter_launcher_icons | ^0.14.4 | legacy pubspec | NO |

Dropped from legacy: `share_plus` (not needed), `path_provider`, `material_ui`, `flutter_launcher_icons` windows target.
**Things CI may reveal** (fix by editing the exact line the error names):
1. `Supabase.initialize(publishableKey: ...)` — copied from legacy; if the resolved version names it `anonKey`, change `lib/main.dart`.
2. Any version conflict from `flutter pub get`.
3. API changes in `printing`/`pdf` (`Printing.layoutPdf`, `Printing.sharePdf`, `pw.Font.ttf`).
4. Lints reported by `flutter analyze` (the code was never formatted or analyzed).
Fonts: DejaVu Sans (free Bitstream Vera/DejaVu license) bundled for PDF Arabic glyphs.
