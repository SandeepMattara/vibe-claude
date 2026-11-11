import 'dart:math';

import 'package:dem_ngay_tet/features/games/logic/bau_cua_logic.dart';
import 'package:dem_ngay_tet/features/games/logic/caro_logic.dart';
import 'package:flutter_test/flutter_test.dart';

/// Đặt một dãy [n] quân [p] từ (r,c) theo hướng (dr,dc).
void _run(CaroBoard b, String p, int r, int c, int dr, int dc, int n) {
  for (var i = 0; i < n; i++) {
    b[r + i * dr][c + i * dc] = p;
  }
}

void main() {
  group('caro – thắng thua', () {
    const dirs = {
      'ngang': (0, 1),
      'dọc': (1, 0),
      'chéo xuôi': (1, 1),
      'chéo ngược': (1, -1),
    };
    dirs.forEach((name, d) {
      test('5 quân liền theo hướng $name', () {
        final b = caroEmptyBoard();
        _run(b, 'X', 8, 10, d.$1, d.$2, 5);
        // Kiểm tra từ quân giữa và quân đầu mút đều ra cùng kết quả.
        for (final i in [0, 2, 4]) {
          final win = caroCheckWin(b, 8 + i * d.$1, 10 + i * d.$2, 'X');
          expect(win, isNotNull);
          expect(win!.winner, 'X');
          expect(win.line.length, 5);
        }
        expect(caroCheckWin(b, 8, 10, 'O'), isNull);
      });
    });

    test('4 quân chưa thắng', () {
      final b = caroEmptyBoard();
      _run(b, 'X', 5, 5, 0, 1, 4);
      expect(caroCheckWin(b, 5, 5, 'X'), isNull);
    });

    test('đúng 5 quân bị chặn hai đầu thì không thắng', () {
      final b = caroEmptyBoard();
      _run(b, 'X', 5, 5, 0, 1, 5);
      b[5][4] = 'O';
      b[5][10] = 'O';
      expect(caroCheckWin(b, 5, 7, 'X'), isNull);
      // Chỉ chặn một đầu thì vẫn thắng.
      b[5][10] = null;
      expect(caroCheckWin(b, 5, 7, 'X'), isNotNull);
    });

    test('mép bàn tính là một đầu chặn', () {
      final b = caroEmptyBoard();
      _run(b, 'X', 0, 0, 0, 1, 5);
      expect(caroCheckWin(b, 0, 2, 'X'), isNotNull);
      b[0][5] = 'O';
      expect(caroCheckWin(b, 0, 2, 'X'), isNull);
    });

    test('6 quân liền vẫn thắng dù bị chặn hai đầu', () {
      final b = caroEmptyBoard();
      _run(b, 'O', 3, 3, 1, 1, 6);
      b[2][2] = 'X';
      b[9][9] = 'X';
      expect(caroCheckWin(b, 5, 5, 'O')?.winner, 'O');
    });
  });

  group('caro – AI', () {
    test('bảng điểm giống bản gốc', () {
      expect(caroLineScore(5, 2), 1e8);
      expect(caroLineScore(4, 2), 0);
      expect(caroLineScore(4, 0), 1e6);
      expect(caroLineScore(4, 1), 1e4);
      expect(caroLineScore(3, 0), 8e3);
      expect(caroLineScore(3, 1), 100);
      expect(caroLineScore(2, 0), 50);
      expect(caroLineScore(2, 1), 5);
      expect(caroLineScore(1, 0), 1);
    });

    test('bàn trống đi (7,7)', () {
      expect(caroBestMove(caroEmptyBoard()), (7, 7));
    });

    test('chặn tứ mở', () {
      for (var seed = 0; seed < 20; seed++) {
        final b = caroEmptyBoard();
        _run(b, 'X', 10, 8, 0, 1, 4); // X ở cột 8..11, hai đầu trống
        b[3][3] = 'O';
        final move = caroBestMove(b, ai: 'O', random: Random(seed));
        expect([(10, 7), (10, 12)], contains(move));
      }
    });

    test('chặn ba mở trước khi thành tứ mở', () {
      final b = caroEmptyBoard();
      _run(b, 'X', 10, 8, 1, 1, 3);
      b[2][2] = 'O';
      final move = caroBestMove(b, ai: 'O', random: Random(1));
      expect([(9, 7), (13, 11)], contains(move));
    });

    test('có nước thắng (không phải chặn gì) thì đánh thắng', () {
      final b = caroEmptyBoard();
      _run(b, 'O', 4, 4, 1, 0, 4); // O dọc 4 quân, mở hai đầu
      b[10][10] = 'X';
      final (r, c) = caroBestMove(b, ai: 'O', random: Random(2));
      b[r][c] = 'O';
      expect(caroCheckWin(b, r, c, 'O')?.winner, 'O');
    });

    test('đặc tính bản gốc: thắng (1e8) và chặn (0.9e8 + 1e7) ngang điểm nhau', () {
      // Công thức của web cho hai loại nước này cùng ~1e8, phần lẻ quyết định.
      // Giữ nguyên để AI trong app đánh giống hệt web.
      final b = caroEmptyBoard();
      _run(b, 'O', 4, 4, 1, 0, 4);
      _run(b, 'X', 10, 8, 0, 1, 4);
      final move = caroBestMove(b, ai: 'O', random: Random(2));
      expect([(3, 4), (8, 4), (10, 7), (10, 12)], contains(move));
    });

    test('đủ nhanh để chạy trên UI thread', () {
      // Bàn dày quân: rải ngẫu nhiên 200 quân.
      final rnd = Random(7);
      final b = caroEmptyBoard();
      for (var i = 0; i < 200; i++) {
        b[rnd.nextInt(caroSize)][rnd.nextInt(caroSize)] = i.isEven ? 'X' : 'O';
      }
      caroBestMove(b, random: rnd); // làm nóng JIT
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        caroBestMove(b, random: rnd);
      }
      final avgMicros = sw.elapsedMicroseconds / 20;
      // ignore: avoid_print
      print('caroBestMove trung bình: ${avgMicros.toStringAsFixed(0)} µs');
      expect(avgMicros, lessThan(16000));
    });
  });

  group('bầu cua', () {
    test('thưởng = (số mặt trùng + 1) × cược', () {
      expect(bauCuaReward({'bau': 100}, ['bau', 'cua', 'tom']), 200);
      expect(bauCuaReward({'bau': 100}, ['bau', 'bau', 'tom']), 300);
      expect(bauCuaReward({'bau': 100}, ['bau', 'bau', 'bau']), 400);
      expect(bauCuaReward({'bau': 100}, ['ga', 'cua', 'tom']), 0);
      expect(bauCuaReward({'bau': 500, 'cua': 1000, 'nai': 100}, ['bau', 'cua', 'cua']),
          500 * 2 + 1000 * 3);
      expect(bauCuaReward({}, ['bau', 'cua', 'cua']), 0);
    });

    test('hằng số của web', () {
      expect(bauCuaStartBalance, 10000);
      expect(bauCuaChips, [100, 500, 1000, 5000]);
      expect(bauCuaSymbols.map((s) => s.id), ['nai', 'bau', 'ga', 'ca', 'cua', 'tom']);
      expect(bauCuaFormat(10000), '10.000');
      expect(bauCuaFormat(500), '500');
      expect(bauCuaFormat(1234567), '1.234.567');
    });

    test('một ván trọn vẹn: đặt → lắc → mở → dọn bàn', () {
      final g = BauCuaGame(random: Random(3));
      g.chip = 500;
      expect(g.placeBet('bau'), isTrue);
      expect(g.placeBet('bau'), isTrue);
      expect(g.placeBet('cua'), isTrue);
      expect(g.balance, 10000 - 1500);
      expect(g.bets, {'bau': 1000, 'cua': 500});

      expect(g.open(), isNull); // chưa lắc thì chưa mở được
      expect(g.roll(), isTrue);
      expect(g.placeBet('tom'), isFalse); // đang lắc không nhận cược
      expect(g.roll(), isFalse);
      g.settle();
      final out = g.open()!;
      expect(out.hadBets, isTrue);
      expect(out.reward, bauCuaReward({'bau': 1000, 'cua': 500}, out.dice));
      expect(g.balance, 10000 - 1500 + out.reward);
      expect(g.history.first, out.dice);
      expect(g.phase, BauCuaPhase.cooldown);

      g.reset();
      expect(g.phase, BauCuaPhase.waiting);
      expect(g.bets, isEmpty);
    });

    test('không đủ xu thì không đặt được; lịch sử giữ 10 ván', () {
      final g = BauCuaGame(random: Random(4));
      g.chip = 5000;
      expect(g.placeBet('ga'), isTrue);
      expect(g.placeBet('ga'), isTrue);
      expect(g.placeBet('ga'), isFalse);
      expect(g.balance, 0);
      g.clearBets();
      expect(g.balance, 10000);

      for (var i = 0; i < 13; i++) {
        g.roll();
        g.settle();
        g.open();
        g.reset();
      }
      expect(g.history.length, 10);
    });

    test('hết xu thì nhận lại vốn', () {
      final g = BauCuaGame()..balance = 50;
      expect(g.isBroke, isTrue);
      expect(g.refill(), isTrue);
      expect(g.balance, 10000);
      expect(g.refill(), isFalse);
    });
  });
}
