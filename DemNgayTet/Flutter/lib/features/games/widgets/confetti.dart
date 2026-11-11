// Pháo giấy mừng thắng — port phần vật lý của thư viện canvas-confetti mà web dùng
// (module 59133 trong chunk `2en70_7q41sr8.js` / `43h098i1sii87.js`).
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

class _Fetti {
  _Fetti({
    required this.x,
    required this.y,
    required this.velocity,
    required this.angle2D,
    required this.tiltAngle,
    required this.color,
    required this.circle,
    required this.totalTicks,
    required this.decay,
    required this.drift,
    required this.gravity,
    required this.scalar,
    required this.wobble,
    required this.wobbleSpeed,
    required this.random,
  });

  double x, y, velocity, angle2D, tiltAngle, wobble, random;
  final double wobbleSpeed, decay, drift, gravity, scalar;
  final Color color;
  final bool circle;
  final int totalTicks;
  int tick = 0;
  double tiltSin = 0, tiltCos = 0, wobbleX = 0, wobbleY = 0;
}

/// Bắn pháo giấy lên [ConfettiLayer] đang gắn với controller này.
class ConfettiController extends ChangeNotifier {
  // Bảng màu mặc định của canvas-confetti (màu của hình minh hoạ, không thuộc theme).
  static const defaultColors = [
    Color(0xFF26CCFF),
    Color(0xFFA25AFD),
    Color(0xFFFF5E7E),
    Color(0xFF88FF5A),
    Color(0xFFFCFF42),
    Color(0xFFFFA62D),
    Color(0xFFFF36FF),
  ];

  final _rnd = Random();
  final List<_Fetti> _fettis = [];
  Size _size = Size.zero;

  bool get isActive => _fettis.isNotEmpty;

  /// Tham số và giá trị mặc định giống `confetti({...})`; [origin] tính theo tỉ lệ khung.
  void fire({
    num particleCount = 50,
    double angle = 90,
    double spread = 45,
    double startVelocity = 45,
    double decay = .9,
    double gravity = 1,
    double drift = 0,
    int ticks = 200,
    Offset origin = const Offset(.5, .5),
    List<Color> colors = defaultColors,
    double scalar = 1,
  }) {
    if (_size.isEmpty) return;
    final radAngle = angle * (pi / 180), radSpread = spread * (pi / 180);
    var n = particleCount < 0 ? 0 : particleCount.floor();
    while (n-- > 0) {
      _fettis.add(_Fetti(
        x: _size.width * origin.dx,
        y: _size.height * origin.dy,
        wobble: 10 * _rnd.nextDouble(),
        wobbleSpeed: min(.11, .1 * _rnd.nextDouble() + .05),
        velocity: .5 * startVelocity + _rnd.nextDouble() * startVelocity,
        angle2D: -radAngle + (.5 * radSpread - _rnd.nextDouble() * radSpread),
        tiltAngle: (.5 * _rnd.nextDouble() + .25) * pi,
        color: colors[n % colors.length],
        circle: _rnd.nextBool(),
        totalTicks: ticks,
        decay: decay,
        drift: drift,
        random: _rnd.nextDouble() + 2,
        gravity: 3 * gravity,
        scalar: scalar,
      ));
    }
    notifyListeners();
  }

  void clear() {
    _fettis.clear();
    notifyListeners();
  }

  /// Một khung hình 1/60 giây của bản gốc.
  void _step() {
    _fettis.removeWhere((f) {
      f.x += cos(f.angle2D) * f.velocity + f.drift;
      f.y += sin(f.angle2D) * f.velocity + f.gravity;
      f.velocity *= f.decay;
      f.wobble += f.wobbleSpeed;
      f.wobbleX = f.x + 10 * f.scalar * cos(f.wobble);
      f.wobbleY = f.y + 10 * f.scalar * sin(f.wobble);
      f.tiltAngle += .1;
      f.tiltSin = sin(f.tiltAngle);
      f.tiltCos = cos(f.tiltAngle);
      f.random = _rnd.nextDouble() + 2;
      f.tick++;
      return f.tick >= f.totalTicks;
    });
  }
}

/// Lớp phủ vẽ pháo giấy; không bắt chạm. Đặt trên cùng của `Stack`.
class ConfettiLayer extends StatefulWidget {
  const ConfettiLayer({super.key, required this.controller});

  final ConfettiController controller;

  @override
  State<ConfettiLayer> createState() => _ConfettiLayerState();
}

class _ConfettiLayerState extends State<ConfettiLayer> with SingleTickerProviderStateMixin {
  static const _frame = Duration(microseconds: 16667);

  late final Ticker _ticker = createTicker(_onTick);
  final _repaint = ValueNotifier(0);
  Duration _last = Duration.zero;
  Duration _acc = Duration.zero;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onFire);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onFire);
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _onFire() {
    if (widget.controller.isActive && !_ticker.isActive) {
      _last = Duration.zero;
      _acc = Duration.zero;
      _ticker.start();
    }
    _repaint.value++;
  }

  void _onTick(Duration elapsed) {
    // Bước cố định 60 Hz để tốc độ rơi không đổi trên màn 120 Hz.
    _acc += elapsed - _last;
    _last = elapsed;
    var steps = 0;
    while (_acc >= _frame && steps < 4) {
      widget.controller._step();
      _acc -= _frame;
      steps++;
    }
    if (steps == 4) _acc = Duration.zero;
    if (steps > 0) _repaint.value++;
    if (!widget.controller.isActive) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, c) {
        widget.controller._size = c.biggest;
        return CustomPaint(
          size: c.biggest,
          painter: _ConfettiPainter(widget.controller, _repaint),
        );
      }),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.controller, Listenable repaint) : super(repaint: repaint);

  final ConfettiController controller;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final f in controller._fettis) {
      final progress = f.tick / f.totalTicks;
      final x1 = f.x + f.random * f.tiltCos, y1 = f.y + f.random * f.tiltSin;
      final x2 = f.wobbleX + f.random * f.tiltCos, y2 = f.wobbleY + f.random * f.tiltSin;
      paint.color = f.color.withValues(alpha: (1 - progress).clamp(0.0, 1.0));
      if (f.circle) {
        canvas.save();
        canvas.translate(f.x, f.y);
        canvas.rotate(pi / 10 * f.wobble);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: 2 * (x2 - x1).abs() * .6,
            height: 2 * (y2 - y1).abs() * .6,
          ),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawPath(
          Path()
            ..moveTo(f.x.floorToDouble(), f.y.floorToDouble())
            ..lineTo(f.wobbleX.floorToDouble(), y1.floorToDouble())
            ..lineTo(x2.floorToDouble(), y2.floorToDouble())
            ..lineTo(x1.floorToDouble(), f.wobbleY.floorToDouble())
            ..close(),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.controller != controller;
}
