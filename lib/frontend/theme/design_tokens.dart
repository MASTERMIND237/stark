part of '../app.dart';

class StarkPalette {
  static bool dark = false;
}

const orange = Color(0xFFFF6600);
const orangeHover = Color(0xFFE65C00);
Color get ink =>
    StarkPalette.dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
Color get muted =>
    StarkPalette.dark ? const Color(0xFFB3B3B3) : const Color(0xFF737373);
Color get canvas =>
    StarkPalette.dark ? const Color(0xFF151515) : const Color(0xFFFAFAFA);
Color get surface => StarkPalette.dark ? const Color(0xFF202020) : Colors.white;
Color get border =>
    StarkPalette.dark ? const Color(0xFF3B3B3B) : const Color(0xFFE5E5E5);
Color get dialogBorder =>
    StarkPalette.dark ? const Color(0xFF626262) : const Color(0xFFB9B9B9);
Color get surfaceSecondary =>
    StarkPalette.dark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F5F5);
Color get selectionTint =>
    StarkPalette.dark ? const Color(0xFF4A2E1D) : const Color(0xFFFFE5D6);
Color get neutralCardBorder =>
    StarkPalette.dark ? const Color(0xFF383838) : const Color(0xFFE7E7E7);
Color get success =>
    StarkPalette.dark ? const Color(0xFF56C78B) : const Color(0xFF16804A);
Color get successTint =>
    StarkPalette.dark ? const Color(0xFF1C3829) : const Color(0xFFE8F2EC);
Color get warning =>
    StarkPalette.dark ? const Color(0xFFE0B253) : const Color(0xFFA16207);
Color get warningTint =>
    StarkPalette.dark ? const Color(0xFF392F1D) : const Color(0xFFF5EFE3);
Color get danger =>
    StarkPalette.dark ? const Color(0xFFFF7272) : const Color(0xFFDC2626);
Color get dangerTint =>
    StarkPalette.dark ? const Color(0xFF3B2222) : const Color(0xFFF7EAEA);
Color get information =>
    StarkPalette.dark ? const Color(0xFF8AB4FF) : const Color(0xFF2563EB);
Color get informationTint =>
    StarkPalette.dark ? const Color(0xFF202D42) : const Color(0xFFE9EFFA);
Color get unavailable =>
    StarkPalette.dark ? const Color(0xFF7A7A7A) : const Color(0xFFA3A3A3);
const productCategories = [
  'Bières',
  'Vins',
  'Spiritueux',
  'Boissons non alcoolisées',
  'Cocktails',
  'Snacks',
  'Autres',
];

// Référence unique pour les cartes produits de l'application.
const cardRadius = 10.0;
BorderSide get cardBorder => BorderSide(color: border);
