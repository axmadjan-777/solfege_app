import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'wave_pulse.dart';
export 'wave_pulse.dart';

/// One clock for the visible waves, including a Hero crossing routes.
/// No timers while the app is hidden or the last painter is detached.
class WaveMotion extends StatefulWidget {
  const WaveMotion({super.key, required this.child});
  final Widget child;
  @override
  State<WaveMotion> createState() => _WaveMotionState();
}

class _WaveMotionState extends State<WaveMotion>
    with SingleTickerProviderStateMixin {
  late final _clock = _WaveClock(this);
  @override
  Widget build(BuildContext context) =>
      _WaveScope(clock: _clock, child: widget.child);
  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }
}

class _WaveScope extends InheritedWidget {
  const _WaveScope({required this.clock, required super.child});
  final _WaveClock clock;
  @override
  bool updateShouldNotify(_WaveScope oldWidget) => oldWidget.clock != clock;
}

class _WaveClock extends ChangeNotifier {
  _WaveClock(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }
  late final Ticker _ticker;
  double time = .4;
  int _last = 0;
  void _tick(Duration elapsed) {
    final ms = elapsed.inMilliseconds;
    if (ms - _last < 30) return;
    time += math.min(60, ms - _last) * .00068;
    _last = ms;
    notifyListeners();
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (!_ticker.isActive) {
      _last = 0;
      _ticker.start();
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class WaveField extends StatelessWidget {
  const WaveField(
      {super.key,
      this.height = 218,
      this.open = false,
      this.success = false,
      this.child,
      this.intensity = 1});
  final double height, intensity;
  final bool open, success;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final animate = TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    final clock = animate
        ? context.dependOnInheritedWidgetOfExactType<_WaveScope>()?.clock
        : null;
    return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: clock == null ? null : (_) => WavePulse.hit(),
        child: SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(
                  child: IgnorePointer(
                      child: RepaintBoundary(
                child: CustomPaint(
                    painter: _WavePainter(clock, open, success, intensity),
                    willChange: clock != null),
              ))),
              if (child != null) child!,
            ])));
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.clock, this.open, this.success, this.intensity)
      : super(repaint: clock);
  final _WaveClock? clock;
  final bool open, success;
  final double intensity;

  static const _spectrum = [
    Color(0xff365bff),
    Color(0xff69efff),
    Color(0xff76a6ff),
    Color(0xffae84ff),
    Color(0xfffa96e5),
    Color(0xffff9889)
  ];
  static const _mint = [
    Color(0xff31bda8),
    Color(0xff82ffed),
    Color(0xff55ced6),
    Color(0xff6faaff),
    Color(0xffb29aff),
    Color(0xffe6c6ff)
  ];
  static final _particles = _dust();
  static List<Offset> _dust() {
    final random = math.Random(24);
    return List.generate(
        360, (_) => Offset(random.nextDouble(), random.nextDouble()));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height;
    final t = clock?.time ?? .4;
    final energy = clock == null ? 0.0 : WavePulse.energy;
    final colors =
        success || (clock != null && WavePulse.success) ? _mint : _spectrum;
    final amplitude = (.78 + .07 * math.sin(2.7 * t) + .34 * energy) *
        intensity.clamp(.15, 1.35);
    final glow = Paint();
    void spot(Offset center, double radius, Color c, double opacity) {
      glow.shader = ui.Gradient.radial(center, radius,
          [c.withValues(alpha: opacity), c.withValues(alpha: 0)]);
      canvas.drawCircle(center, radius, glow);
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final middle = Offset(w * .5, h * .5);
    canvas.save();
    canvas.translate(middle.dx, middle.dy);
    canvas.scale(w / 390, h / 290);
    spot(const Offset(-105, 0), 145, colors[0], .28 + energy * .14);
    spot(const Offset(65, 0), 145, colors[3], .22 + energy * .14);
    spot(const Offset(170, 0), 103, colors[5], .15);
    canvas.restore();
    final dust = Paint();
    for (final point in _particles) {
      final v = point.dy;
      final f = math.sin(v * math.pi);
      dust.color = colors[(point.dx * 6).floor()].withValues(alpha: .5 * f * f);
      canvas.drawCircle(Offset(point.dx * w, v * h), .27 + .38 * f, dust);
    }

    final shader = ui.Gradient.linear(
        Offset.zero, Offset(w, 0), colors, [0, .17, .36, .57, .79, 1]);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..shader = shader
      ..blendMode = BlendMode.plus;
    final compact = h < 110;
    final steps = w < 160 ? 40 : 96, count = compact ? 14 : 33;
    final paths = List.generate(count * 2, (_) => Path());
    final points = <Offset>[];
    // Interpolate two families of curves. Precompute the expensive harmonics
    // once per x coordinate instead of once per strand.
    for (int i = 0; i <= steps; i++) {
      final u = 2 * i / steps - 1, x = i * w / steps;
      final a = -math.sin(u * 4.4 + t * .42 + .42) * 63 -
          math.sin(u * 7.8 - t * .66 + 1.9) * 24;
      final b = math.sin(u * 4.8 - t * .62 + .6) * 41 +
          math.sin(u * 8.6 + t * .43) * 19;
      final c = 54 * math.sin(u * 4.3 + t * .52 + 2) + 5;
      final mod = math.sin(u * 3.6 + t + .7) * 42;
      final hole = open ? 86 * math.exp(-u * u * 3) : 0;
      final dy = 11 * math.sin(u * 2.8 - t * .59);
      for (int j = 0; j < count; j++) {
        final p = j / (count - 1),
            q = p * math.sqrt(p),
            k = math.sin(q * math.pi) * mod;
        for (int layer = 0; layer < 2; layer++) {
          final y = layer == 0
              ? a * (1 - q) + b * q + k
              : b * (1 - q) + c * q + k * .5;
          final disp = y * (open ? .58 : 1) +
              (layer == 0 ? hole : -hole) * (1 - .36 * q);
          final py = h * (.5 + (amplitude * disp + dy) / 290);
          final path = paths[layer * count + j];
          if (i == 0) {
            path.moveTo(x, py);
          } else {
            path.lineTo(x, py);
          }
          if (!compact &&
              j == 0 &&
              ((layer == 0 && (i == 25 || i == 85)) ||
                  (layer == 1 && i == 59))) {
            points.add(Offset(x, py));
          }
        }
      }
    }
    for (int i = 0; i < paths.length; i++) {
      final edge = i % count == 0;
      if (edge && !compact) {
        for (final stroke in const [(16.0, .045), (7.0, .09), (3.0, .17)]) {
          pen
            ..strokeWidth = stroke.$1
            ..color = Colors.white.withValues(alpha: stroke.$2);
          canvas.drawPath(paths[i], pen);
        }
      }
      pen
        ..strokeWidth = edge ? (compact ? .86 : 1.32) + energy * .7 : .57
        ..color = Colors.white.withValues(
            alpha: edge
                ? .87
                : i % 4 == 0
                    ? .41
                    : .25);
      canvas.drawPath(paths[i], pen);
    }
    for (final pt in points) {
      final c = colors[(pt.dx / w * 6).floor()];
      spot(pt, 24, c, .45);
      spot(pt, 8, c, .75);
      spot(pt, 3.8, Colors.white, 1);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      clock != old.clock ||
      open != old.open ||
      success != old.success ||
      intensity != old.intensity;
}

class WavePlayButton extends StatelessWidget {
  const WavePlayButton(
      {super.key,
      required this.onPressed,
      this.playing = false,
      this.size = 82,
      this.label = 'Слушать'});
  final VoidCallback? onPressed;
  final bool playing;
  final double size;
  final String label;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xdf6979cf), Color(0xef30285f), Color(0xdf8d80dc)]),
        border: Border.all(color: Colors.white60),
        boxShadow: [
          const BoxShadow(
              color: Color(0x776e59e2), blurRadius: 28, spreadRadius: 5),
          for (final r in [12.0, 24.0])
            BoxShadow(
                color: Colors.white.withValues(alpha: .055), spreadRadius: r)
        ],
      ),
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        style: IconButton.styleFrom(
            fixedSize: Size.square(size), foregroundColor: Colors.white),
        icon: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            child: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                key: ValueKey(playing),
                size: size * .54)),
      ),
    );
  }
}
