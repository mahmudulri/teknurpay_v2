import 'package:flutter/material.dart';

import 'qr_theme_list.dart';

/// One look of the Quick Recharge widget and popup.
///
/// The list is generated with the native drawables and Kotlin colours from
/// one spec, so the widget and the popup always match:
/// edit tool/qr_themes_gen.py and run `python tool/qr_themes_gen.py`.
class QrTheme {
  const QrTheme({
    required this.id,
    required this.nameKey,
    required this.background,
    required this.border,
    required this.field,
    required this.fieldBorder,
    required this.button,
    required this.buttonText,
    required this.pill,
    required this.title,
    required this.text,
    required this.muted,
    required this.dark,
    this.glossy = false,
    this.image,
    this.popup,
  });

  final String id;
  final String nameKey;
  final LinearGradient background;
  final Color border;
  final Color field;
  final Color fieldBorder;
  final Gradient button;
  final Color buttonText;
  final Color pill;
  final Color title;
  final Color text;
  final Color muted;

  /// Light text on a dark or colourful surface.
  final bool dark;

  /// Shine on the upper part and a light rim.
  final bool glossy;

  /// Picture background (asset path), drawn under the content.
  final String? image;

  /// Popup surface when the widget's own background is too see-through.
  final Gradient? popup;

  static List<QrTheme> get all => qrThemeList;

  static QrTheme byId(String? id) =>
      all.firstWhere((t) => t.id == id, orElse: () => all.first);

  Gradient get popupBackground => popup ?? background;

  /// Background for a card of this theme (gradient, or picture + gradient).
  BoxDecoration decoration({required BorderRadius radius, bool popup = false}) {
    final picture = image;
    return BoxDecoration(
      gradient: popup ? popupBackground : background,
      image: picture == null
          ? null
          : DecorationImage(
              image: AssetImage(picture),
              fit: BoxFit.cover,
              // Slightly darker in the popup so text stays readable.
              colorFilter: popup
                  ? const ColorFilter.mode(Color(0x33000000), BlendMode.darken)
                  : null,
            ),
      borderRadius: radius,
      border: Border.all(color: border),
    );
  }
}

/// Shine on the upper part of a glossy surface. Put it in a Stack that fills
/// the surface, above the background and below the content.
class QrGloss extends StatelessWidget {
  const QrGloss({super.key, required this.radius, this.height = 0.45});

  final double radius;

  /// Part of the height covered by the shine.
  final double height;

  @override
  Widget build(BuildContext context) {
    final shine = (height * 100).round();
    return Positioned.fill(
      child: IgnorePointer(
        child: Column(
          children: [
            Expanded(
              flex: shine,
              child: Container(
                margin: const EdgeInsets.fromLTRB(2, 1, 2, 0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(radius),
                    bottom: Radius.elliptical(radius * 3, radius * .8),
                  ),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x4DFFFFFF), Color(0x00FFFFFF)],
                  ),
                ),
              ),
            ),
            Spacer(flex: 100 - shine),
          ],
        ),
      ),
    );
  }
}

/// A small, static picture of the widget in [theme], for the Settings page:
/// balance / last recharge (a tap anywhere opens the popup)
class QrWidgetPreview extends StatelessWidget {
  const QrWidgetPreview({super.key, required this.theme});

  final QrTheme theme;

  @override
  Widget build(BuildContext context) {
    final t = theme;
    final card = SizedBox(
      height: 44,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: t.decoration(radius: BorderRadius.circular(14)),
            ),
          ),
          if (t.glossy) const QrGloss(radius: 14),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '12,450 AFN',
                          maxLines: 1,
                          style: TextStyle(
                            color: t.text,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 30,
                              height: 4,
                              decoration: BoxDecoration(
                                color: t.muted.withValues(alpha: .6),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 3),
                            Container(
                              width: 4,
                              height: 4,
                              decoration: const BoxDecoration(
                                color: Color(0xff16A34A),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    // See-through looks need a wallpaper behind them to be judged.
    final colors = t.background.colors;
    final seeThrough =
        t.image == null && (colors.first.a < .8 || colors.last.a < .8);
    return Container(
      padding: const EdgeInsets.all(6),
      alignment: Alignment.center,
      decoration: seeThrough
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xff2B6FD6),
                  Color(0xff7C3AED),
                  Color(0xff0B1730),
                ],
              ),
            )
          : null,
      child: card,
    );
  }
}
