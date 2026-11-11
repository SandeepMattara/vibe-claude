import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../logic/caro_logic.dart';

/// Bàn cờ 21×21. Trên iPhone ô được giữ tối thiểu [minCell] để dễ chạm — bàn lớn hơn
/// khung thì kéo/zoom bằng `InteractiveViewer`; trên iPad bàn nằm trọn trong khung.
class CaroBoardView extends StatefulWidget {
  const CaroBoardView({
    super.key,
    required this.board,
    required this.winLine,
    required this.lastMove,
    required this.onCellTap,
  });

  static const minCell = 30.0;

  final CaroBoard board;
  final List<(int, int)> winLine;
  final (int, int)? lastMove;
  final void Function(int row, int col) onCellTap;

  @override
  State<CaroBoardView> createState() => _CaroBoardViewState();
}

class _CaroBoardViewState extends State<CaroBoardView> {
  final _transform = TransformationController();
  double _viewport = 0;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final viewport = min(c.maxWidth, c.maxHeight);
      final cell = max(viewport / caroSize, CaroBoardView.minCell);
      final side = cell * caroSize;

      final board = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final col = (d.localPosition.dx / cell).floor();
          final row = (d.localPosition.dy / cell).floor();
          if (row >= 0 && row < caroSize && col >= 0 && col < caroSize) {
            widget.onCellTap(row, col);
          }
        },
        child: CustomPaint(
          size: Size.square(side),
          painter: _BoardPainter(widget.board, widget.winLine, widget.lastMove),
        ),
      );

      if (side <= viewport + .5) {
        return Center(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: board));
      }

      // Lần đầu (hoặc khi xoay máy) đưa vùng giữa bàn vào khung nhìn.
      if (_viewport != viewport) {
        _viewport = viewport;
        final shift = -(side - viewport) / 2;
        _transform.value = Matrix4.translationValues(shift, shift, 0);
      }
      return Center(
        child: SizedBox.square(
          dimension: viewport,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: InteractiveViewer(
              transformationController: _transform,
              constrained: false,
              minScale: viewport / side,
              maxScale: 2.5,
              child: board,
            ),
          ),
        ),
      );
    });
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.board, this.winLine, this.lastMove);

  // Màu bàn cờ giữ theo web (thuộc về bàn chơi, không theo theme).
  static const _grid = Color(0xFFEADCC8);
  static const _cell = Color(0xFFFBF6ED);
  static const _win = Color(0xFFFDE68A);
  static const _stoneO = Color(0xFF44403C);

  final CaroBoard board;
  final List<(int, int)> winLine;
  final (int, int)? lastMove;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / caroSize;
    canvas.drawRect(Offset.zero & size, Paint()..color = _grid);

    final fill = Paint();
    final xPaint = Paint()
      ..color = AppColors.tetRed
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = cell * .12;
    final oPaint = Paint()
      ..color = _stoneO
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * .12;
    final lastPaint = Paint()
      ..color = AppColors.primaryDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, cell * .06);

    for (var r = 0; r < caroSize; r++) {
      for (var c = 0; c < caroSize; c++) {
        final rect = Rect.fromLTWH(c * cell + .5, r * cell + .5, cell - 1, cell - 1);
        fill.color = winLine.contains((r, c)) ? _win : _cell;
        canvas.drawRect(rect, fill);
        final stone = board[r][c];
        final center = rect.center;
        if (stone == 'X') {
          final h = cell * .7 / 2 * .7; // icon X chiếm 70% ô, nét vẽ nằm trong 70% icon
          canvas.drawLine(center - Offset(h, h), center + Offset(h, h), xPaint);
          canvas.drawLine(center - Offset(h, -h), center + Offset(h, -h), xPaint);
        } else if (stone == 'O') {
          canvas.drawCircle(center, cell * .6 / 2 * .8, oPaint);
        }
        if (lastMove == (r, c)) canvas.drawRect(rect.deflate(1), lastPaint);
      }
    }
  }

  // Bàn cờ được thay bằng bản sao mới sau mỗi nước nên luôn vẽ lại.
  @override
  bool shouldRepaint(_BoardPainter old) =>
      old.board != board || old.winLine != winLine || old.lastMove != lastMove;
}

/// Hình bàn cờ nhỏ cho thẻ "Cờ Caro" ở trang danh sách (web dùng `/caro-board.svg`,
/// Flutter không đọc SVG nếu không thêm package nên vẽ lại bằng canvas).
class CaroArt extends StatelessWidget {
  const CaroArt({super.key});

  @override
  Widget build(BuildContext context) =>
      const AspectRatio(aspectRatio: 1, child: CustomPaint(painter: _ArtPainter()));
}

class _ArtPainter extends CustomPainter {
  const _ArtPainter();

  static const _n = 7;
  // Một thế cờ minh hoạ: X sắp thành 5 trên đường chéo.
  static const _x = [(1, 1), (2, 2), (3, 3), (4, 4), (2, 4), (4, 2)];
  static const _o = [(1, 3), (3, 2), (3, 4), (5, 3), (2, 3)];

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _n;
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * .08));
    canvas.clipRRect(rrect);
    canvas.drawRect(Offset.zero & size, Paint()..color = _BoardPainter._cell);
    final line = Paint()
      ..color = _BoardPainter._grid
      ..strokeWidth = max(1, size.width * .012);
    for (var i = 1; i < _n; i++) {
      canvas.drawLine(Offset(i * cell, 0), Offset(i * cell, size.height), line);
      canvas.drawLine(Offset(0, i * cell), Offset(size.width, i * cell), line);
    }
    final xPaint = Paint()
      ..color = AppColors.tetRed
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = cell * .12;
    final oPaint = Paint()
      ..color = _BoardPainter._stoneO
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * .12;
    for (final (r, c) in _x) {
      final ctr = Offset((c + .5) * cell, (r + .5) * cell);
      final h = cell * .24;
      canvas.drawLine(ctr - Offset(h, h), ctr + Offset(h, h), xPaint);
      canvas.drawLine(ctr - Offset(h, -h), ctr + Offset(h, -h), xPaint);
    }
    for (final (r, c) in _o) {
      canvas.drawCircle(Offset((c + .5) * cell, (r + .5) * cell), cell * .26, oPaint);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => false;
}
