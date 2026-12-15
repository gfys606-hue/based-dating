import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme.dart';

/// The opening (about 5.5 seconds, tap to skip): no photography -- just the house's own shiny
/// brass finish on dark walnut. A closed doorway splits down the middle, a seam of gold light
/// finds the gap, and its two leaves slide apart as the light behind floods out. "The Door"
/// rises out of the glow in the house's metal gradient, then "is not for everyone." Plays once
/// each time the app is opened -- turn it off for good in You → Appearance.
class DoorIntro extends StatefulWidget {
  const DoorIntro({super.key, required this.child});
  final Widget child;

  static bool _played = false; // once per launch (survives light/dark rebuilds)

  @override
  State<DoorIntro> createState() => _DoorIntroState();
}

class _DoorIntroState extends State<DoorIntro> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 5500));
  bool _show = !DoorIntro._played && B.introEnabled.value;
  bool _fading = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    if (!_show) return;
    DoorIntro._played = true;
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // first time we have a context to check: skip straight through for anyone who turned
    // off animations on their phone, otherwise start
    if (_show && !_started) {
      _started = true;
      if (MediaQuery.of(context).disableAnimations) {
        _finish();
      } else {
        _c.forward();
      }
    }
  }

  void _finish() {
    if (_fading || !mounted) return;
    setState(() => _fading = true);
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _show = false);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The app keeps the same spot in the tree before and after, so it isn't rebuilt from scratch
    return Stack(fit: StackFit.expand, children: [
      widget.child,
      if (_show)
        AnimatedOpacity(
          opacity: _fading ? 0 : 1,
          duration: const Duration(milliseconds: 500),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _finish,
            child: ColoredBox(
              color: const Color(0xFF0B0704),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  size: Size.infinite,
                  painter: _IntroPainter(_c.value,
                      pad: MediaQuery.of(context).padding,
                      big: GoogleFonts.cormorantGaramond(fontWeight: FontWeight.w700),
                      small: GoogleFonts.cormorantGaramond(fontWeight: FontWeight.w600, fontStyle: FontStyle.italic),
                      hint: GoogleFonts.manrope(fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

double _seg(double t, double a, double b, [Curve curve = Curves.linear]) =>
    curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

class _IntroPainter extends CustomPainter {
  _IntroPainter(this.t, {required this.pad, required this.big, required this.small, required this.hint});
  final double t;
  final EdgeInsets pad;
  final TextStyle big, small, hint;

  static const _warm = Color(0xFFFFAE52);
  static const _panelTop = Color(0xFF3E2817);
  static const _panelBottom = Color(0xFF140C06);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;

    // ---- timeline ----
    final frameIn = _seg(t, 0.04, 0.16, Curves.easeOutBack).clamp(0.0, 1.0);
    final seam = _seg(t, 0.14, 0.26) * (1 - _seg(t, 0.30, 0.42));
    final slide = _seg(t, 0.28, 0.62, Curves.easeInOutCubic);
    final burst = _seg(t, 0.30, 0.64, Curves.easeOut);
    final panelOut = _seg(t, 0.55, 0.70); // the leaves fade once they've cleared the frame
    final glow = _seg(t, 0.18, 0.55, Curves.easeOut) * (1 - 0.35 * _seg(t, 0.64, 0.90));
    final rise = _seg(t, 0.52, 0.72, Curves.easeOutCubic);
    final second = _seg(t, 0.60, 0.78, Curves.easeOut);
    final textOut = 1 - _seg(t, 0.93, 1.0);
    final black = _seg(t, 0.95, 1.0);

    final centre = Offset(w / 2, h * 0.42);
    final frameW = math.min(w * 0.56, 340.0);
    final frameH = math.min(h * 0.6, 520.0);
    final doorRect = Rect.fromCenter(center: centre, width: frameW, height: frameH);

    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0B0704));

    // 1. ambient wash: the light behind the door, bleeding into the whole room
    if (glow > 0) {
      canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = ui.Gradient.radial(centre, math.max(w, h) * 0.75, [_warm.withOpacity(0.22 * glow), Colors.transparent],
                const [0.0, 1.0]));
    }

    // 2. a soft halo around the whole frame, like the metalGlow behind a card
    if (frameIn > 0) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(doorRect.inflate(14), const Radius.circular(12)),
          Paint()
            ..color = B.gold.withOpacity(0.30 * frameIn)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26));
    }

    // 3. the burst of light through the gap, growing as the leaves pull apart
    if (burst > 0) {
      final br = Rect.fromCenter(center: centre, width: frameW * (0.25 + 0.95 * burst), height: frameH * (0.9 + 0.3 * burst));
      canvas.drawRect(
          br,
          Paint()
            ..shader = ui.Gradient.radial(centre, br.longestSide * 0.52, [_warm.withOpacity(0.85 * burst), Colors.transparent], const [
              0.0,
              1.0
            ])
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30));
    }

    // 4. the two leaves of the door, sliding apart to clear the frame
    final panelOpacity = frameIn * (1 - panelOut);
    if (panelOpacity > 0) {
      final panelW = frameW / 2;
      final dx = slide * panelW * 1.15;
      final leftBase = Rect.fromLTRB(doorRect.left, doorRect.top, doorRect.left + panelW, doorRect.bottom);
      final rightBase = Rect.fromLTRB(doorRect.left + panelW, doorRect.top, doorRect.right, doorRect.bottom);
      _panel(canvas, leftBase.shift(Offset(-dx, 0)), panelOpacity, seamGlow: seam, edge: _Edge.right);
      _panel(canvas, rightBase.shift(Offset(dx, 0)), panelOpacity, seamGlow: seam, edge: _Edge.left);
    }

    // 5. the words rise out of the glow
    final from = centre;
    final bigSize = math.min(72.0, w * 0.16);
    final finalY = math.min(h - pad.bottom - bigSize * 2.0, h * 0.72);
    _riseMetal(canvas, size, 'The Door', big.copyWith(fontSize: bigSize, letterSpacing: 2), rise, rise, from, Offset(w / 2, finalY),
        textOut);
    _rise(canvas, size, 'is not for everyone.', small.copyWith(fontSize: bigSize * 0.48, color: const Color(0xFFEDE3C8)), rise, second,
        from + Offset(0, bigSize * 0.11), Offset(w / 2, finalY + bigSize * 0.92), textOut);

    // 6. a little grain and a vignette, so the glow doesn't read as a flat gradient
    _grain(canvas, size);

    // tap to skip
    final hintA = 0.30 * _seg(t, 0.04, 0.10) * (1 - _seg(t, 0.45, 0.52));
    if (hintA > 0) {
      final tp = TextPainter(
          text: TextSpan(
              text: 'TAP TO ENTER',
              style: hint.copyWith(fontSize: 10.5, letterSpacing: 3.2, color: Colors.white.withOpacity(hintA))),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(w / 2 - tp.width / 2, h - pad.bottom - 34));
    }

    if (black > 0) canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black.withOpacity(black));
  }

  /// One leaf of the door: dark walnut with a vertical sheen, a shiny brass frame all around
  /// (the same finish as every button and card on the app), and a bright seam on the hinge-less
  /// edge where the light first finds the gap.
  void _panel(Canvas canvas, Rect rect, double opacity, {required double seamGlow, required _Edge edge}) {
    if (opacity <= 0 || rect.width <= 0 || rect.height <= 0) return;
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas.save();
    canvas.saveLayer(rect.inflate(60), Paint()..color = Colors.white.withOpacity(opacity));
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_panelTop, _panelBottom])
              .createShader(rect));
    const GradientBoxBorder(gradient: B.metal, width: 1.4).paint(canvas, rect, borderRadius: BorderRadius.circular(6));
    if (seamGlow > 0) {
      final x = edge == _Edge.right ? rect.right : rect.left;
      final seamRect = Rect.fromLTRB(x - 10, rect.top, x + 10, rect.bottom);
      canvas.drawRect(
          seamRect,
          Paint()
            ..shader = LinearGradient(
                    begin: edge == _Edge.right ? Alignment.centerLeft : Alignment.centerRight,
                    end: edge == _Edge.right ? Alignment.centerRight : Alignment.centerLeft,
                    colors: [_warm.withOpacity(0), _warm.withOpacity(0.9 * seamGlow)])
                .createShader(seamRect));
    }
    canvas.restore();
    canvas.restore();
  }

  /// A line of text that starts small and dim and rises toward you.
  void _rise(Canvas canvas, Size size, String text, TextStyle style, double p, double show, Offset from, Offset to, double fade) {
    fade *= show;
    if (p <= 0 || fade <= 0) return;
    final pos = Offset.lerp(from, to, p)!;
    final scale = 0.12 + 0.88 * p;
    final tp = TextPainter(
        text: TextSpan(
            text: text,
            style: style.copyWith(
              color: style.color!.withOpacity(((0.15 + 0.85 * p) * fade).clamp(0.0, 1.0)),
              shadows: [
                Shadow(color: _warm.withOpacity((0.55 * (1 - p * 0.5) * fade).clamp(0.0, 1.0)), blurRadius: 28),
                Shadow(color: Colors.black.withOpacity((0.85 * fade).clamp(0.0, 1.0)), blurRadius: 12, offset: const Offset(0, 2)),
              ],
            )),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center)
      ..layout(maxWidth: size.width - 32);
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  /// Same rise as [_rise], but filled with the house's shiny brass gradient (the same finish
  /// as every button and card frame) instead of a flat color, so the title catches the light.
  void _riseMetal(Canvas canvas, Size size, String text, TextStyle style, double p, double show, Offset from, Offset to, double fade) {
    fade *= show;
    if (p <= 0 || fade <= 0) return;
    final pos = Offset.lerp(from, to, p)!;
    final scale = 0.12 + 0.88 * p;
    final opacity = ((0.15 + 0.85 * p) * fade).clamp(0.0, 1.0);
    final plain = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textAlign: TextAlign.center)
      ..layout(maxWidth: size.width - 32);
    final box = Rect.fromLTWH(-plain.width / 2, -plain.height / 2, plain.width, plain.height);
    final metallic = TextPainter(
        text: TextSpan(
            text: text,
            style: style.copyWith(
              shadows: [
                Shadow(color: _warm.withOpacity((0.55 * (1 - p * 0.5)).clamp(0.0, 1.0)), blurRadius: 28),
                Shadow(color: Colors.black.withOpacity(0.85), blurRadius: 12, offset: const Offset(0, 2)),
              ],
              foreground: Paint()..shader = B.metal.createShader(box),
            )),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center)
      ..layout(maxWidth: size.width - 32);
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale);
    canvas.saveLayer(box.inflate(40), Paint()..color = Colors.white.withOpacity(opacity));
    metallic.paint(canvas, Offset(-metallic.width / 2, -metallic.height / 2));
    canvas.restore();
    canvas.restore();
  }

  void _grain(Canvas canvas, Size size) {
    final r = math.Random((t * 600).floor());
    final light = <Offset>[], dark = <Offset>[];
    final count = (size.width * size.height / 300).clamp(600, 4500).toInt();
    for (var i = 0; i < count; i++) {
      final p = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
      (i.isEven ? light : dark).add(p);
    }
    canvas.drawPoints(ui.PointMode.points, light, Paint()
      ..color = Colors.white.withOpacity(.03)
      ..strokeWidth = 1.2);
    canvas.drawPoints(ui.PointMode.points, dark, Paint()
      ..color = Colors.black.withOpacity(.16)
      ..strokeWidth = 1.2);
    final c = size.center(Offset.zero);
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(c, size.longestSide * 0.62, [Colors.transparent, Colors.black.withOpacity(.72)], const [0.45, 1]));
  }

  @override
  bool shouldRepaint(_IntroPainter old) => old.t != t;
}

enum _Edge { left, right }
