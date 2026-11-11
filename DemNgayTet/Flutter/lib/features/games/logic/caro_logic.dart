// Luật + AI cờ caro, port từ chunk `2en70_7q41sr8.js` (module 97323) của locdaunam.com.
// Thuần Dart (không import Flutter) để test được. Tên hàm gốc ghi trong comment.
import 'dart:math';

/// Bàn 21×21 (JS: `Array(21).fill(null).map(()=>Array(21).fill(null))`).
const int caroSize = 21;

/// Ô trống là `null`, quân là `'X'` hoặc `'O'`.
typedef CaroBoard = List<List<String?>>;

/// 4 hướng quét: ngang, dọc, chéo xuôi, chéo ngược.
const List<(int, int)> _dirs = [(0, 1), (1, 0), (1, 1), (1, -1)];

CaroBoard caroEmptyBoard() =>
    List.generate(caroSize, (_) => List<String?>.filled(caroSize, null));

CaroBoard caroCopyBoard(CaroBoard b) => [for (final row in b) [...row]];

String caroOther(String player) => player == 'X' ? 'O' : 'X';

bool _inside(int r, int c) => r >= 0 && r < caroSize && c >= 0 && c < caroSize;

class CaroWin {
  const CaroWin(this.winner, this.line);

  final String winner;

  /// Các ô của đường thắng, ô vừa đánh đứng đầu.
  final List<(int, int)> line;
}

/// JS `b(e,t,n,a)`: kiểm tra nước vừa đánh tại ([row],[col]) có thắng không.
///
/// Thắng khi có ≥5 quân liền. Riêng trường hợp đúng 5 quân mà **cả hai đầu bị chặn**
/// (mép bàn hoặc quân đối phương) thì không tính — luật "chặn hai đầu" của caro Việt.
CaroWin? caroCheckWin(CaroBoard board, int row, int col, String? player) {
  if (player == null) return null;
  for (final (dr, dc) in _dirs) {
    var count = 1;
    final line = <(int, int)>[(row, col)];
    for (var k = 1; k < 5; k++) {
      final r = row + k * dr, c = col + k * dc;
      if (_inside(r, c) && board[r][c] == player) {
        count++;
        line.add((r, c));
      } else {
        break;
      }
    }
    for (var k = 1; k < 5; k++) {
      final r = row - k * dr, c = col - k * dc;
      if (_inside(r, c) && board[r][c] == player) {
        count++;
        line.add((r, c));
      } else {
        break;
      }
    }
    if (count >= 5) {
      if (count == 5) {
        var fwd = 0;
        for (var k = 1; k < 5; k++) {
          final r = row + k * dr, c = col + k * dc;
          if (_inside(r, c) && board[r][c] == player) {
            fwd++;
          } else {
            break;
          }
        }
        var back = 0;
        for (var k = 1; k < 5; k++) {
          final r = row - k * dr, c = col - k * dc;
          if (_inside(r, c) && board[r][c] == player) {
            back++;
          } else {
            break;
          }
        }
        final r1 = row + (fwd + 1) * dr, c1 = col + (fwd + 1) * dc;
        final r2 = row - (back + 1) * dr, c2 = col - (back + 1) * dc;
        final blocked1 = !_inside(r1, c1) || (board[r1][c1] != null && board[r1][c1] != player);
        final blocked2 = !_inside(r2, c2) || (board[r2][c2] != null && board[r2][c2] != player);
        if (blocked1 && blocked2) continue;
      }
      return CaroWin(player, line);
    }
  }
  return null;
}

/// JS `y(e,t)`: điểm của một hàng [count] quân với [blocked] đầu bị chặn (0–2).
double caroLineScore(int count, int blocked) {
  if (count >= 5) return 1e8;
  if (blocked == 2) return 0;
  if (count == 4) return blocked == 0 ? 1e6 : 1e4;
  if (count == 3) return blocked == 0 ? 8e3 : 100;
  if (count == 2) return blocked == 0 ? 50 : 5;
  return 1;
}

/// JS `v(e,t,n,a)`: tổng điểm 4 hướng nếu [player] đặt quân vào ô trống ([row],[col]).
double caroEvaluate(CaroBoard board, String player, int row, int col) {
  var total = 0.0;
  for (final (dr, dc) in _dirs) {
    var count = 1, blocked = 0;
    var r = row + dr, c = col + dc;
    while (_inside(r, c) && board[r][c] == player) {
      count++;
      r += dr;
      c += dc;
    }
    if (!_inside(r, c) || (board[r][c] != null && board[r][c] != player)) blocked++;
    r = row - dr;
    c = col - dc;
    while (_inside(r, c) && board[r][c] == player) {
      count++;
      r -= dr;
      c -= dc;
    }
    if (!_inside(r, c) || (board[r][c] != null && board[r][c] != player)) blocked++;
    total += caroLineScore(count, blocked);
  }
  return total;
}

/// AI của web (hàm ẩn danh trong `useEffect` chế độ "pve"): chọn nước cho [ai].
///
/// Tìm 1 lớp: ứng viên là ô trống cách quân bất kỳ ≤2 ô; điểm = công + 0.9 × thủ,
/// cộng thêm 1e7 khi điểm thủ ≥ 8e5 (phải chặn ngay); hoà điểm thì chọn ngẫu nhiên.
/// Bàn trống → (7,7) như bản gốc.
(int, int) caroBestMove(CaroBoard board, {String ai = 'O', Random? random}) {
  final human = caroOther(ai);
  var best = double.negativeInfinity;
  var bestMoves = <(int, int)>[];
  // Set của Dart giữ thứ tự chèn như Set của JS.
  final candidates = <int>{};

  if (!board.any((row) => row.any((cell) => cell != null))) return (7, 7);

  for (var r = 0; r < caroSize; r++) {
    for (var c = 0; c < caroSize; c++) {
      if (board[r][c] == null) continue;
      for (var dr = -2; dr <= 2; dr++) {
        for (var dc = -2; dc <= 2; dc++) {
          final rr = r + dr, cc = c + dc;
          if (_inside(rr, cc) && board[rr][cc] == null) candidates.add(rr * caroSize + cc);
        }
      }
    }
  }
  if (candidates.isEmpty) return (7, 7);

  for (final key in candidates) {
    final r = key ~/ caroSize, c = key % caroSize;
    final attack = caroEvaluate(board, ai, r, c);
    final defend = caroEvaluate(board, human, r, c);
    var score = attack + 0.9 * defend;
    if (defend >= 8e5) score += 1e7;
    if (score > best) {
      best = score;
      bestMoves = [(r, c)];
    } else if (score == best) {
      bestMoves.add((r, c));
    }
  }
  if (bestMoves.isEmpty) return (7, 7);
  return bestMoves[(random ?? Random()).nextInt(bestMoves.length)];
}
