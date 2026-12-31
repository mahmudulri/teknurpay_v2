import 'dart:convert';

import 'package:flutter/services.dart';

/// Texts for the Quick Recharge popup and widget.
///
/// Uses the same translation files as the app (assets/langs/*.json). Missing
/// keys fall back to English, so a gap in a translation never shows a raw key.
class QrStrings {
  QrStrings(this._map);

  final Map<String, String> _map;

  static const Map<String, String> english = {
    'QR_TITLE': 'Afghan Recharge',
    'QR_SETTINGS': 'Settings',
    'QR_QUICK_RECHARGE': 'Quick Recharge',
    'QR_QUICK_PIN': 'Quick Recharge PIN',
    'QR_PIN_SET': 'PIN is set',
    'QR_PIN_NOT_SET': 'PIN is not set',
    'QR_SET_PIN': 'Set PIN',
    'QR_CHANGE_PIN': 'Change PIN',
    'QR_REMOVE_PIN': 'Remove PIN',
    'QR_PIN_INFO':
        'This 4-digit PIN is saved only on this phone. The home screen widget asks for it before every recharge.',
    'QR_CURRENT_PIN': 'Current PIN',
    'QR_NEW_PIN': 'New PIN',
    'QR_CONFIRM_NEW_PIN': 'Confirm new PIN',
    'QR_PIN_MISMATCH': 'PINs do not match',
    'QR_PIN_4_DIGITS': 'PIN must be 4 digits',
    'QR_WRONG_PIN': 'Wrong PIN',
    'QR_PIN_LOCKED': 'Too many wrong attempts. Try again in {s} seconds.',
    'QR_PIN_SAVED': 'PIN saved',
    'QR_PIN_REMOVED': 'PIN removed',
    'QR_SAVE': 'Save',
    'QR_WIDGET_DESIGN': 'Widget design',
    'QR_WIDGET_DESIGN_INFO': 'Choose how the widget looks on your home screen.',
    'QR_THEME_LIGHT': 'Light',
    'QR_THEME_DARK': 'Dark',
    'QR_THEME_OCEAN': 'Ocean',
    'QR_THEME_GLASS': 'Frosted glass',
    'QR_THEME_TRANSPARENT': 'Transparent',
    'QR_THEME_SUNSET': 'Sunset',
    'QR_ADD_WIDGET': 'Add widget to home screen',
    'QR_ADD_WIDGET_INFO':
        'Or long-press your home screen → Widgets → TekNur Pay.',
    'QR_HINT': '07X XXX XXXX',
    'QR_TAP_TO_RECHARGE': 'Tap + to recharge',
    'QR_LAST': 'Last',
    'QR_NO_RECHARGE_YET': 'No recharge yet',
    'QR_BALANCE': 'Balance',
    'QR_CUSTOM': 'Custom',
    'QR_ENTER_NUMBER': 'Enter a valid number',
    'QR_MIN_AMOUNT': 'Minimum amount is 30 AFN',
    'QR_CONFIRM_RECHARGE': 'Confirm recharge',
    'QR_ENTER_PIN': 'Enter Quick PIN',
    'QR_PROCESSING': 'Processing…',
    'QR_RECHARGE_SUCCESS': 'Recharge successful',
    'QR_RECHARGE_PENDING': 'Recharge is pending',
    'QR_RECHARGE_FAILED': 'Recharge failed',
    'QR_NEW_RECHARGE': 'New recharge',
    'QR_SUCCESS': 'Success',
    'QR_PENDING': 'Pending',
    'UNDER_PROCESS': 'Under Process',
    'QR_FAILED': 'Failed',
    'QR_LOGIN_REQUIRED': 'Please log in to the app first.',
    'QR_SET_PIN_FIRST':
        'Set your Quick Recharge PIN in the app: Menu → Settings.',
    'QR_OPEN_APP': 'Open app',
    'QR_REQUIRE_PIN': 'Require PIN',
    'QR_REQUIRE_PIN_INFO':
        'When on, the widget asks for the PIN before every recharge. When off, it recharges right away.',
    'QR_NETWORK_ERROR': 'Network error. Check your connection.',
    'QR_TRY_AGAIN': 'Try again',
    'QR_CANCEL': 'Cancel',
    'QR_CONTINUE': 'Continue',
    'QR_THEME_FOREST': "Forest Night",
    'QR_THEME_DUNES': "Desert Dunes",
    'QR_THEME_SKYLINE': "City Night",
    'QR_THEME_SEASUNSET': "Sea Sunset",
    'QR_THEME_NORTHERN': "Northern Lights",
    'QR_THEME_SNOWPEAKS': "Snow Peaks",
    'QR_THEME_SILVERLINES': "Silver Lines",
    'QR_THEME_ROSELINES': "Rose Lines",
    'QR_THEME_SYNTHWAVE': "Synthwave",
    'QR_THEME_HILLS': "Green Hills",
    'QR_THEME_LAKE': "Lake Reflection",
    'QR_THEME_BLOSSOM': "Cherry Blossom",
    'QR_THEME_LOWPOLY': "Low Poly",
    'QR_THEME_CIRCUIT': "Circuit",
    'QR_ENTER_AMOUNT': "Enter an amount",
    'QR_MIN_AMOUNT_TITLE': "Minimum amount",
    'QR_MIN_AMOUNT_SWITCH': "Require minimum 30 AFN",
    'QR_MIN_AMOUNT_INFO': "Turn off to allow small amounts like 1, 2 or 3 AFN from the widget. The server may still reject amounts it does not accept.",
    'QR_THEME_AURORA': "Aurora",
    'QR_THEME_SUNSETGLOW': "Sunset Glow",
    'QR_THEME_EMERALD': "Emerald",
    'QR_THEME_CANDY': "Candy Pop",
    'QR_THEME_NEON': "Midnight Neon",
    'QR_THEME_GOLD': "Gold Luxe",
    'QR_THEME_CRYSTAL': "Crystal",
    'QR_THEME_TINT': "Blue Tint",
    'QR_THEME_SMOKE': "Smoke",
    'QR_THEME_GALAXY': "Galaxy",
    'QR_THEME_WAVES': "Ocean Waves",
    'QR_THEME_BOKEH': "Bokeh Lights",
    'QR_THEME_MESH': "Color Mesh",
    'QR_THEME_MOUNTAINS': "Mountains",
    'QR_THEME_LINES': "Gold Lines",
  };

  String t(String key, {Map<String, String> args = const {}}) {
    var value = _map[key];
    if (value == null || value.trim().isEmpty) value = english[key] ?? key;
    args.forEach((k, v) => value = value!.replaceAll('{$k}', v));
    return value!;
  }

  static const Map<String, String> _files = {
    'en': 'en-US',
    'fa': 'fa-IR',
    'ar': 'ar-AE',
    'tr': 'tr-TR',
    'ps': 'ps-AF',
    'bn': 'bn-BD',
  };

  /// Loads translations for [iso] without touching the app's controllers or
  /// storage (used by the popup, which runs in its own engine).
  static Future<QrStrings> load(String iso) async {
    try {
      final file = _files[iso] ?? 'en-US';
      final raw = await rootBundle.loadString('assets/langs/$file.json');
      final data = (jsonDecode(raw) as Map).map(
        (k, v) => MapEntry(k.toString(), v.toString()),
      );
      return QrStrings(data);
    } catch (_) {
      return QrStrings(const {});
    }
  }

  static bool isRtl(String iso) => const ['fa', 'ar', 'ps'].contains(iso);

  /// Labels the native widget shows.
  Map<String, String> widgetLabels() => {
    'title': t('QR_TITLE'),
    'balance': t('QR_BALANCE'),
    'hint': t('QR_TAP_TO_RECHARGE'),
    'last': t('QR_LAST'),
    'none': t('QR_NO_RECHARGE_YET'),
    'success': t('QR_SUCCESS'),
    'pending': t('QR_PENDING'),
    'processing': t('UNDER_PROCESS'),
    'failed': t('QR_FAILED'),
    'rejected': t('QR_REJECTED'),
    'r_success': t('QR_RECHARGE_SUCCESS'),
    'r_pending': t('QR_RECHARGE_PENDING'),
    'r_failed': t('QR_RECHARGE_FAILED'),
    'new': t('QR_NEW_RECHARGE'),
  };
}
