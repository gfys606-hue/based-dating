import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widgets/castle.dart';

/// Based design tokens. Every screen (and every future module: search, shop,
/// groups) uses these, so the whole platform looks and feels like one app.
///
/// Light and dark: each token has two values. [B.isDark] is set by the app root
/// (follows the phone's setting unless the user picks Light/Dark in You → Appearance),
/// and the whole app rebuilds when it changes.
class B {
  static bool isDark = false;
  static Color _c(int light, int dark) => Color(isDark ? dark : light);

  // The look follows the opening: a lamplit study. Dark mode is the study at night (walnut,
  // old leather, brass, warm lamplight); light mode is the pages of an old book (parchment and ink).

  // Text
  static Color get ink => _c(0xFF2A1A0F, 0xFFF1E6D0); // main text (sepia ink / warm ivory)
  static Color get ink2 => _c(0xFF4E3826, 0xFFD6C5A6); // secondary text
  static Color get muted => _c(0xFF7A6248, 0xFF9E8B70); // captions

  // Surfaces
  static Color get bg => _c(0xFFF3EADA, 0xFF110B07); // page background (parchment / near-black walnut)
  static Color get card => _c(0xFFFBF6EC, 0xFF1B130D);
  static Color get line => _c(0xFFDCCBAE, 0xFF33251A);
  static Color get fill => _c(0xFFEADCC2, 0xFF261A11); // soft fills: toggles, placeholders, dividers
  static Color get avatarFill => _c(0xFFE0CDAA, 0xFF33241A);

  // Panels (side rail, call panel, your chat bubbles): dark walnut in both modes. Text on them is ivory.
  static Color get panel => _c(0xFF2B1B10, 0xFF0A0604);
  static Color get panelRaised => _c(0xFF3E2817, 0xFF22170F);
  static const onPanelMuted = Color(0xFFBCA889);
  static const panelAccent = Color(0xFFD9A84E); // brass for small text on panels

  // Brass: the signature color (the intro's words). Main buttons, the logo dot, highlights.
  static const gold = Color(0xFFD9A84E);
  static const onGold = Color(0xFF1C0E07); // text on brass

  // The bright off-white from the logo artwork — the "BASED" lettering itself, not the metal.
  static const bright = Color(0xFFFFF6E9);

  // Polished-metal finish: a shiny copper-bronze gradient for buttons, badges, and anything
  // that should catch the light. Same stops as the site's --metal token, so app and web match.
  static const metal = LinearGradient(
    begin: Alignment(-0.7, -1),
    end: Alignment(0.7, 1),
    colors: [
      Color(0xFFFFF6E9),
      Color(0xFFF5DDB0),
      Color(0xFFEBAF63),
      Color(0xFFD4924B),
      Color(0xFFA9672E),
      Color(0xFF6B3F1C),
      Color(0xFFC27A3C),
      Color(0xFFFFF6E9),
      Color(0xFFB9833F),
    ],
    stops: [0.0, 0.10, 0.26, 0.42, 0.56, 0.66, 0.82, 0.94, 1.0],
  );
  static List<BoxShadow> get metalGlow => [
        const BoxShadow(color: Color(0x73000000), blurRadius: 24, spreadRadius: -8, offset: Offset(0, 12)),
        BoxShadow(color: gold.withOpacity(isDark ? 0.26 : 0.18), blurRadius: 28, spreadRadius: -8, offset: const Offset(0, 4)),
      ];
  // Same brass finish as [metal], dimmed -- for a frame that should read as shiny but quiet
  // (an unselected rail button, say), rather than the full-strength button/badge treatment.
  static LinearGradient metalWithOpacity(double o) =>
      LinearGradient(begin: metal.begin as Alignment, end: metal.end as Alignment, stops: metal.stops, colors: [for (final c in metal.colors) c.withOpacity(o)]);
  // brass for text and icons on the page: deeper on parchment so it stays readable
  static Color get goldInk => _c(0xFF94621C, 0xFFD9A84E);
  // The feature card on Home (tonight's call): oxblood leather in both modes.
  static Color get hero => _c(0xFF5C1F14, 0xFF4E1A11);
  static Color get slogan => _c(0xFF6E3B1C, 0xFFD9A84E);

  // Cognac / amber: the ONE action color (links, selected things, switches).
  // Premium members can pick another finish for it in You → Appearance ([palette]).
  static Color get accent => switch (palette.value) {
        'emerald' => _c(0xFF2F6B4F, 0xFF7CC4A0),
        'oxblood' => _c(0xFF8A2A22, 0xFFE38A7C),
        'midnight' => _c(0xFF2F4A7A, 0xFF8FB0E6),
        _ => _c(0xFF8C4A1C, 0xFFE0A955),
      };
  static Color get accentSoft => switch (palette.value) {
        'emerald' => _c(0xFFDCEBDF, 0xFF15261C),
        'oxblood' => _c(0xFFF1DAD5, 0xFF2E1512),
        'midnight' => _c(0xFFDCE3F0, 0xFF141C2B),
        _ => _c(0xFFEFDDBE, 0xFF2E2014),
      };
  static Color get accentMid => switch (palette.value) {
        'emerald' => _c(0xFF9CC7AE, 0xFF2E5A42),
        'oxblood' => _c(0xFFD9A49B, 0xFF5E2A23),
        'midnight' => _c(0xFFA7B8D8, 0xFF2D3F60),
        _ => _c(0xFFD6B585, 0xFF5C4126),
      }; // radar rings
  static Color get accentStrong => switch (palette.value) {
        'emerald' => _c(0xFF245A41, 0xFF9AD8B8),
        'oxblood' => _c(0xFF6E201A, 0xFFEEA195),
        'midnight' => _c(0xFF243B63, 0xFFA9C2EE),
        _ => _c(0xFF6E3B1C, 0xFFE6B866),
      }; // accent-colored text on soft fills

  /// Premium themes: the accent finish. 'brass' is the house look.
  static const palettes = {'brass': 'Brass', 'emerald': 'Emerald', 'oxblood': 'Oxblood', 'midnight': 'Midnight'};
  static final palette = ValueNotifier<String>('brass');

  static Future<void> loadPalette() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getString('palette');
      if (v != null && palettes.containsKey(v)) palette.value = v;
    } catch (_) {}
  }

  static Future<void> setPalette(String v) async {
    palette.value = palettes.containsKey(v) ? v : 'brass';
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('palette', palette.value);
    } catch (_) {}
  }

  // Status
  static Color get urgent => _c(0xFF9A2E1E, 0xFFE58A62); // under 24h, and anything destructive (oxblood / ember)
  static Color get urgentSoft => _c(0xFFF2DCD0, 0xFF3A1C12);
  static Color get soon => _c(0xFF8C4A1C, 0xFFE0B57A); // under 2 days (cognac / amber)
  static Color get soonSoft => _c(0xFFEFDDBE, 0xFF2E2014);
  static Color get ok => _c(0xFF4B6B38, 0xFF9DBB7E); // bottle green
  static Color get okSoft => _c(0xFFE6EBD7, 0xFF1E2616);
  static Color get okInk => _c(0xFF34502A, 0xFFBFD6A6); // text on okSoft

  // Traffic-light colors used for small status dots and counts, toned to sit in the room
  static const good = Color(0xFF6E9A4E);
  static const caution = Color(0xFFD99A3A);
  static const bad = Color(0xFFC0533A);

  static const radius = 4.0; // near-square corners: gallery-sharp
  static const navHeight = 70.0;
  static const navClearance = 28.0; // bottom padding at the end of scrolling pages

  // Barely-there shadows; edges come from fine hairlines instead.
  static List<BoxShadow> get shadow => isDark
      ? const [BoxShadow(color: Color(0x66000000), blurRadius: 16, spreadRadius: -8, offset: Offset(0, 6))]
      : const [BoxShadow(color: Color(0x142A1A0F), blurRadius: 12, spreadRadius: -6, offset: Offset(0, 4))];

  // A hairline with a touch of brass in it, for a slightly jewelled edge instead of flat grey.
  static Color get lineWarm => Color.lerp(line, gold, isDark ? 0.22 : 0.16)!;

  static BoxDecoration cardBox({Color? border}) => BoxDecoration(
        color: card.withOpacity(isDark ? 0.90 : 0.93), // the castle walls show faintly around the edges
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow,
        // No explicit color asked for: frame the card/post in the house brass finish instead of
        // a flat hairline, so every card on every page catches the light like the buttons do.
        // A caller asking for a specific color (urgent, caution, "live now"...) still gets that
        // flat color -- those are status frames, not decoration, and shouldn't go metallic.
        border: border != null ? Border.all(color: border, width: 1.5) : GradientBoxBorder(gradient: metalWithOpacity(isDark ? 0.8 : 0.9), width: 1.2),
      );

  /// An embossed "key cap" for the active tab on the nav bar / rail: a raised, lit-from-above
  /// chip instead of a flat fill, so the bar reads as something with physical buttons on it.
  static BoxDecoration raisedTab({double radius = 4}) => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(panelRaised, Colors.white, 0.08)!, panelRaised, Color.lerp(panelRaised, Colors.black, 0.3)!],
          stops: const [0, 0.4, 1],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: GradientBoxBorder(gradient: metal, width: 1.2),
        boxShadow: const [
          BoxShadow(color: Color(0x4D000000), blurRadius: 8, offset: Offset(0, 3)),
        ],
      );

  /// A sunken "socket" the tabs sit in — the counterpart to [raisedTab], so the bar itself
  /// reads as carved-in rather than just a flat panel.
  static BoxDecoration get sunkenBar => BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(6),
        border: Border(top: BorderSide(color: Colors.black.withOpacity(.5), width: 1)),
        boxShadow: [
          const BoxShadow(color: Color(0x73000000), blurRadius: 30, spreadRadius: -10, offset: Offset(0, 12)),
          BoxShadow(color: Colors.white.withOpacity(.05), blurRadius: 0, spreadRadius: 0, offset: const Offset(0, 1)),
        ],
      );

  // Type: an elegant serif for display/headings (speakeasy menu feel), a crisp sans for everything else.
  static TextStyle display(double size) =>
      GoogleFonts.cormorantGaramond(fontSize: size * 1.1, fontWeight: FontWeight.w700, color: ink, height: 1.0);

  static TextStyle heading(double size) =>
      GoogleFonts.cormorantGaramond(fontSize: size * 1.1, fontWeight: FontWeight.w700, color: ink, height: 1.1);

  static TextStyle get label => GoogleFonts.manrope(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 2.2, color: muted);

  /// The slogan, set in italic serif.
  static TextStyle get sloganStyle => GoogleFonts.cormorantGaramond(fontSize: 16, fontStyle: FontStyle.italic, fontWeight: FontWeight.w600, color: slogan);

  // ---------- Appearance setting: System / Light / Dark ----------
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.system);

  static Future<void> loadMode() async {
    try {
      final p = await SharedPreferences.getInstance();
      mode.value = ThemeMode.values.firstWhere((m) => m.name == p.getString('theme_mode'), orElse: () => ThemeMode.system);
    } catch (_) {}
  }

  static Future<void> setMode(ThemeMode m) async {
    mode.value = m;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('theme_mode', m.name);
    } catch (_) {}
  }

  // ---------- Opening (widgets/opening.dart): on by default, off in You → Appearance ----------
  static final introEnabled = ValueNotifier<bool>(true);

  /// True when the opening already played in the last half hour, here or on the website's homepage
  /// (on the web they share the browser's storage), so one visit only sees it once.
  static bool introJustSeen = false;

  static Future<void> loadIntroSetting() async {
    try {
      final p = await SharedPreferences.getInstance();
      introEnabled.value = p.getBool('intro_enabled') ?? true;
      final ago = DateTime.now().millisecondsSinceEpoch - (p.getInt('intro_seen_at') ?? 0);
      introJustSeen = ago < const Duration(minutes: 30).inMilliseconds;
    } catch (_) {}
  }

  static Future<void> markIntroSeen() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('intro_seen_at', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  static Future<void> setIntroEnabled(bool v) async {
    introEnabled.value = v;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('intro_enabled', v);
    } catch (_) {}
  }

  /// Body text a touch heavier than default so it reads crisp on dark backgrounds.
  static TextTheme _bolder(TextTheme t) => t.copyWith(
        bodyLarge: t.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        bodyMedium: t.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
        bodySmall: t.bodySmall?.copyWith(fontWeight: FontWeight.w500),
        titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      );

  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: accent,
      onPrimary: isDark ? onGold : const Color(0xFFFBF6EC),
      secondary: gold,
      onSecondary: onGold,
      surface: bg,
      onSurface: ink,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent, // pages sit in the castle (widgets/castle.dart)
      canvasColor: bg,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: StairsTransitions(),
        TargetPlatform.iOS: StairsTransitions(),
        TargetPlatform.macOS: StairsTransitions(),
        TargetPlatform.windows: StairsTransitions(),
        TargetPlatform.linux: StairsTransitions(),
        TargetPlatform.fuchsia: StairsTransitions(),
      }),
      dividerColor: line,
    );
    return base.copyWith(
      textTheme: _bolder(GoogleFonts.manropeTextTheme(base.textTheme)).apply(bodyColor: ink, displayColor: ink),
      iconTheme: IconThemeData(color: ink2),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent, // painted by backgroundBuilder below
          foregroundColor: onGold,
          shadowColor: Colors.transparent,
          elevation: 0,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
          textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, letterSpacing: 1.6),
        ).copyWith(
          // Brushed-brass finish instead of a flat gold fill, with a real bevel (bright top
          // edge, dark bottom edge) and a press-down move — a button that looks pushable.
          backgroundBuilder: (context, states, child) {
            final pressed = states.contains(WidgetState.pressed);
            return AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(0, pressed ? 2 : 0, 0),
              decoration: BoxDecoration(
                gradient: metal,
                borderRadius: BorderRadius.circular(3),
                boxShadow: pressed
                    ? [BoxShadow(color: Colors.black.withOpacity(.45), blurRadius: 6, offset: const Offset(0, 1))]
                    : metalGlow,
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(pressed ? 0.08 : 0.38),
                    Colors.transparent,
                    Colors.black.withOpacity(pressed ? 0.3 : 0.16),
                  ],
                  stops: const [0, 0.5, 1],
                ),
              ),
              child: child,
            );
          },
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size(0, 52),
          side: BorderSide(color: lineWarm, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
          textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, letterSpacing: 1.2),
        ).copyWith(
          // A faint top rim-light so the outline reads as a groove, not just a flat line.
          backgroundBuilder: (context, states, child) => DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              border: Border(top: BorderSide(color: Colors.white.withOpacity(isDark ? .06 : .5), width: 1)),
            ),
            child: child,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: accent)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? card : bg,
        hintStyle: TextStyle(color: muted),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(2), borderSide: BorderSide(color: line, width: 1)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(2), borderSide: BorderSide(color: line, width: 1)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(2), borderSide: BorderSide(color: accent, width: 1.5)),
      ),
      appBarTheme: AppBarTheme(backgroundColor: Colors.transparent, foregroundColor: ink, elevation: 0, scrolledUnderElevation: 0),
      cardColor: card,
      dialogTheme: DialogThemeData(backgroundColor: card),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: card, modalBackgroundColor: card),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? (isDark ? onGold : Colors.white) : muted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? accent : fill),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: panel,
        contentTextStyle: const TextStyle(color: Color(0xFFF1E6D0)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}

/// A border painted with a gradient (plain [Border] only takes flat colors). Used for the
/// house "shiny brass" frame on cards, posts and rail buttons -- paints a ring the width of
/// [width] in [gradient], following whatever corner radius the box itself is drawn with.
class GradientBoxBorder extends BoxBorder {
  const GradientBoxBorder({required this.gradient, this.width = 1.0});
  final Gradient gradient;
  final double width;

  @override
  BorderSide get top => BorderSide(width: width, color: const Color(0x00000000));
  @override
  BorderSide get bottom => BorderSide(width: width, color: const Color(0x00000000));

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(width);

  @override
  bool get isUniform => true;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection, BoxShape shape = BoxShape.rectangle, BorderRadius? borderRadius}) {
    final RRect outer = (borderRadius ?? BorderRadius.zero).resolve(textDirection).toRRect(rect);
    final RRect inner = outer.deflate(width);
    final Path ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(outer)
      ..addRRect(inner);
    canvas.drawPath(ring, Paint()..shader = gradient.createShader(rect));
  }

  @override
  ShapeBorder scale(double t) => GradientBoxBorder(gradient: gradient, width: width * t);
}
