import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../brand.dart';
import '../theme.dart';
import 'opening_shape.dart';

/// The opening (about 3.5 seconds, tap to skip): a grey social feed races past and stops dead, its
/// posts flip over into bronze blocks, and the blocks build the B. Then the slogan, and you're in.
/// Plays once per visit -- the website's homepage shows the same one and shares the "already seen"
/// mark (site/intro.js) -- and can be turned off for good in You → Appearance.
class Opening extends StatefulWidget {
  const Opening({super.key, required this.child});
  final Widget child;

  static bool _played = false; // once per launch (survives light/dark rebuilds)

  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening> with SingleTickerProviderStateMixin {
  static const double _seconds = 3.1;
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: (_seconds * 1000).round()));
  bool _show = !Opening._played && B.introEnabled.value && !B.introJustSeen;
  bool _fading = false;
  bool _started = false;
  ui.Image? _mark;
  _Scene? _scene;

  @override
  void initState() {
    super.initState();
    if (!_show) return;
    Opening._played = true;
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
        _start();
      }
    }
  }

  Future<void> _start() async {
    B.markIntroSeen();
    try {
      final data = await rootBundle.load('assets/intro/b.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      if (!mounted || _fading) return;
      setState(() => _mark = frame.image);
      _c.forward();
    } catch (_) {
      _finish(); // no picture, no opening
    }
  }

  void _finish() {
    if (_fading || !mounted) return;
    setState(() => _fading = true);
    Future<void>.delayed(const Duration(milliseconds: 400), () {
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
    final mark = _mark;
    // The app keeps the same spot in the tree before and after, so it isn't rebuilt from scratch
    return Stack(fit: StackFit.expand, children: [
      widget.child,
      if (_show)
        AnimatedOpacity(
          opacity: _fading ? 0 : 1,
          duration: const Duration(milliseconds: 400),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _finish,
            child: ColoredBox(
              color: const Color(0xFF0A0A0B),
              child: mark == null
                  ? const SizedBox.expand()
                  : LayoutBuilder(builder: (context, box) {
                      final size = Size(box.maxWidth, box.maxHeight);
                      var scene = _scene;
                      if (scene == null || scene.size != size) {
                        scene = _Scene(size);
                        _scene = scene;
                      }
                      final s = scene;
                      return AnimatedBuilder(
                        animation: _c,
                        builder: (context, _) => CustomPaint(
                          size: Size.infinite,
                          painter: _OpeningPainter(
                            _c.value * _seconds,
                            scene: s,
                            mark: mark,
                            words: GoogleFonts.manrope(fontWeight: FontWeight.w800),
                          ),
                        ),
                      );
                    }),
            ),
          ),
        ),
    ]);
  }
}

double _seg(double a, double b, double x) => ((x - a) / (b - a)).clamp(0.0, 1.0);
double _smooth(double a, double b, double x) {
  final v = _seg(a, b, x);
  return v * v * (3 - 2 * v);
}

double _mix(double a, double b, double t) => a + (b - a) * t;
double _inOut(double x) => Curves.easeInOutCubic.transform(x.clamp(0.0, 1.0));

/// One building block: its outline around its own centre, and where that centre belongs in the B.
class _Block {
  _Block(List<double> p, this.spin) {
    var l = double.infinity, t = double.infinity, r = 0.0, b = 0.0;
    for (var i = 0; i < p.length; i += 2) {
      l = math.min(l, p[i]);
      r = math.max(r, p[i]);
      t = math.min(t, p[i + 1]);
      b = math.max(b, p[i + 1]);
    }
    centre = Offset((l + r) / 2, (t + b) / 2);
    for (var i = 0; i < p.length; i += 2) {
      final x = p[i] - centre.dx, y = p[i + 1] - centre.dy;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
  }
  final double spin;
  final Path path = Path();
  late final Offset centre;
}

/// One post in the feed: which column and row it sits in, and which of the few looks it has.
class _Post {
  const _Post(this.x, this.y, this.look);
  final double x, y;
  final int look;
}

/// Everything that depends only on the screen's size, worked out once.
class _Scene {
  _Scene(this.size) {
    final w = size.width, h = size.height;
    postW = (w * .32).clamp(120.0, 210.0);
    postH = postW * 1.3;
    final gap = postW * .09;
    final cols = (w / (postW + gap)).ceil() + 3, rows = (h / (postH + gap)).ceil() + 4;
    span = rows * (postH + gap);
    travel = h * 2.1;
    for (var i = 0; i < cols; i++) {
      for (var j = 0; j < rows; j++) {
        posts.add(_Post((i - (cols - 1) / 2) * (postW + gap),
            (j - (rows - 1) / 2) * (postH + gap) + (i.isOdd ? postH * .5 : 0.0), i * 5 + j * 3));
      }
    }
    markH = math.min(math.min(h * .36, w * .62 * markHeight / markWidth), 340.0);
    centre = Offset(w / 2, h * .42);
    // the posts nearest the middle are the ones that turn into blocks
    double far(_Post p) {
      final d = place(p, stop + 1) - centre;
      return Offset(d.dx, d.dy * .8).distance;
    }

    final near = [...posts]..sort((a, b) => far(a).compareTo(far(b)));
    chosen = near.take(blocks.length).toList();
    chosenSet = chosen.toSet();
  }

  static const double stop = .55; // when the feed hits the wall
  static const double tilt = -.17;
  static final List<_Block> blocks = () {
    final r = math.Random(7);
    return [for (final p in markBlocks) _Block(p, (r.nextDouble() - .5) * .9)];
  }();

  final Size size;
  final List<_Post> posts = [];
  late final List<_Post> chosen;
  late final Set<_Post> chosenSet;
  late final double postW, postH, span, travel, markH;
  late final Offset centre;

  /// Where a post is on screen [t] seconds in.
  Offset place(_Post p, double t) {
    var moved = travel * (1 - math.pow(1 - _seg(0, stop, t), 1.9).toDouble());
    if (t > stop) moved -= 9 * math.exp(-(t - stop) * 14) * math.sin((t - stop) * 52); // the jolt
    final y = (p.y - moved + span * .5) % span - span * .5; // Dart's % is never negative
    return Offset(size.width / 2 + p.x * math.cos(tilt) - y * math.sin(tilt),
        size.height / 2 + p.x * math.sin(tilt) + y * math.cos(tilt));
  }
}

class _OpeningPainter extends CustomPainter {
  _OpeningPainter(this.t, {required this.scene, required this.mark, required this.words});
  final double t; // seconds
  final _Scene scene;
  final ui.Image mark;
  final TextStyle words;

  static const double _firstLand = .98, _lastLand = 1.72, _built = 1.80;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    _feed(canvas, size);
    if (t > .6 && t < _built) _blocks(canvas);
    if (t >= _built) {
      _logo(canvas, size);
      _slogan(canvas, size);
    }
  }

  void _feed(Canvas canvas, Size size) {
    final gone = _smooth(.62, 1.05, t);
    if (gone >= 1) return;
    final speed = 1 - _seg(0, _Scene.stop, t);
    final w = scene.postW, h = scene.postH;
    for (final p in scene.posts) {
      if (t > .6 && scene.chosenSet.contains(p)) continue;
      final at = scene.place(p, t);
      if (at.dx < -w || at.dx > size.width + w || at.dy < -h || at.dy > size.height + h) continue;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(_Scene.tilt);
      if (speed > .25) {
        for (var i = 0; i < 4; i++) {
          _post(canvas, Offset(0, i * h * .10 * speed), p.look, (1 - gone) * .30);
        }
      } else {
        _post(canvas, Offset.zero, p.look, 1 - gone);
      }
      canvas.restore();
    }
  }

  /// A made-up post: grey shapes only.
  void _post(Canvas canvas, Offset at, int look, double alpha) {
    final w = scene.postW, h = scene.postH;
    void bar(double x, double y, double bw, double bh, double r, Color c) => canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(at.dx + x, at.dy + y, bw, bh), Radius.circular(r)),
        Paint()..color = c.withOpacity(alpha));
    bar(-w / 2, -h / 2, w, h, w * .08, const Color(0xFF23262B));
    canvas.drawCircle(at + Offset(-w * .36, -h * .40), w * .055, Paint()..color = const Color(0xFF59606B).withOpacity(alpha));
    bar(-w * .27, -h * .425, w * .34, h * .02, 3, const Color(0xFF59606B));
    bar(-w * .27, -h * .385, w * .22, h * .016, 3, const Color(0xFF3B4048));
    if (look % 3 != 0) {
      bar(-w * .43, -h * .31, w * .86, h * .56, w * .048, look.isOdd ? const Color(0xFF474D57) : const Color(0xFF363B43));
    } else {
      const lines = [.84, .74, .86, .62, .80, .44];
      for (var i = 0; i < lines.length; i++) {
        bar(-w * .43, -h * .30 + i * h * .085, w * lines[i], h * .03, 4, const Color(0xFF454B55));
      }
    }
    bar(-w * .43, h * .33, w * .10, h * .035, 4, const Color(0xFF6B727E));
    bar(-w * .29, h * .33, w * .16, h * .035, 4, const Color(0xFF454B55));
  }

  Rect get _wholeMark => Rect.fromLTWH(0, 0, mark.width.toDouble(), mark.height.toDouble());

  void _blocks(Canvas canvas) {
    final scale = scene.markH / markHeight;
    final n = _Scene.blocks.length;
    for (var i = 0; i < n; i++) {
      final b = _Scene.blocks[i];
      final land = _mix(_firstLand, _lastLand, i / (n - 1));
      final k = _seg(land - .42, land, t), e = _inOut(k);
      if (k <= 0 && i >= scene.chosen.length) continue;
      final post = scene.chosen[i % scene.chosen.length];
      final from = scene.place(post, _Scene.stop + 1);
      final home = scene.centre + (b.centre - const Offset(markWidth / 2, markHeight / 2)) * scale;
      final arc = math.sin(math.pi * e);
      final turn = math.cos(math.pi * e); // 1 = the post faces us, -1 = the bronze side does
      canvas.save();
      canvas.translate(_mix(from.dx, home.dx, e), _mix(from.dy, home.dy, e) - arc * 40);
      if (turn > 0) {
        final s = _mix(1, .5, (e * 2).clamp(0.0, 1.0));
        canvas.rotate(_Scene.tilt * (1 - e));
        canvas.scale(math.max(turn * s, .001), s);
        _post(canvas, Offset.zero, post.look, 1);
      } else {
        final pop = k >= 1 ? 1 + .07 * math.exp(-(t - land) * 20) : 1 + .55 * arc;
        canvas.rotate(b.spin * (1 - e));
        canvas.scale(math.max(-turn, .001) * scale * pop, scale * pop);
        canvas.save();
        canvas.clipPath(b.path);
        canvas.drawImageRect(mark, _wholeMark, Rect.fromLTWH(-b.centre.dx, -b.centre.dy, markWidth, markHeight),
            Paint()..filterQuality = FilterQuality.medium);
        final shine = .75 * (1 - _seg(.5, 1, e));
        if (shine > 0) canvas.drawPath(b.path, Paint()..color = const Color(0xFFFFD6A0).withOpacity(shine));
        canvas.restore();
        final seam = .85 * (1 - _seg(1.66, _built, t));
        if (seam > 0) {
          canvas.drawPath(
              b.path,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.4
                ..color = const Color(0xFF140903).withOpacity(seam));
        }
      }
      canvas.restore();
    }
  }

  void _logo(Canvas canvas, Size size) {
    final s = 1 + .05 * math.exp(-(t - _built) * 11);
    final h = scene.markH * s, w = h * markWidth / markHeight;
    final box = Rect.fromCenter(center: scene.centre, width: w, height: h);
    final glow = .34 * Curves.easeOutCubic.transform(_seg(1.8, 2.2, t));
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(scene.centre, h * 1.15,
              [const Color(0xFFD9823E).withOpacity(glow), const Color(0x00D9823E)], [.08, 1]));
    canvas.drawImageRect(mark, _wholeMark, box, Paint()..filterQuality = FilterQuality.medium);
    // a glint runs across the finished metal
    final q = _seg(1.82, 2.42, t);
    if (q > 0 && q < 1) {
      final x = box.left + _mix(-.35, 1.6, q) * w;
      canvas.saveLayer(box, Paint()..blendMode = BlendMode.screen);
      canvas.drawImageRect(mark, _wholeMark, box, Paint()..filterQuality = FilterQuality.medium);
      canvas.drawRect(
          box,
          Paint()
            ..blendMode = BlendMode.srcIn
            ..shader = ui.Gradient.linear(Offset(x - w * .22, box.top), Offset(x + w * .22, box.top + h * .3),
                const [Color(0x00FFEED2), Color(0xE6FFEED2), Color(0x00FFEED2)], const [0, .5, 1]));
      canvas.restore();
    }
  }

  void _slogan(Canvas canvas, Size size) {
    final alpha = _seg(2.0, 2.2, t);
    if (alpha <= 0) return;
    final rise = (1 - Curves.easeOutQuart.transform(_seg(2.0, 2.4, t))) * 22;
    final type = (size.width * .064).clamp(24.0, 44.0);
    final line = TextPainter(
      text: TextSpan(
          text: slogan,
          style: words.copyWith(
              fontSize: type, height: 1.1, letterSpacing: -.02 * type, color: const Color(0xFFF6F3EE).withOpacity(alpha))),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.min(size.width * .9, 640.0));
    line.paint(
        canvas,
        Offset((size.width - line.width) / 2,
            scene.centre.dy + scene.markH / 2 + math.max(26.0, size.height * .04) + rise));
  }

  @override
  bool shouldRepaint(_OpeningPainter old) => old.t != t || old.scene != scene || old.mark != mark;
}
