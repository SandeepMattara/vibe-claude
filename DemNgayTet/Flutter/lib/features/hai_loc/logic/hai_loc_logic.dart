// Port phần logic thuần của trang /hai-loc-dau-xuan
// (chunk gốc: 2co9gnfvizrfb.js — module 61412, hàm `j()`).
//
// Web: lắc 2s → gọi AI lấy lời luận giải + `Math.floor(Math.random() * O.length)` rút một
// thẻ lộc → chờ 1.5s → hiện thẻ. App không có backend nên lời luận giải được thay bằng
// một quẻ rút ngẫu nhiên từ bộ quẻ có sẵn, cùng cách rút đều như web; không nhớ theo ngày
// (web cũng cho gieo lại tuỳ ý).

import 'dart:math';

abstract final class HaiLocLogic {
  /// Thời lượng lắc ống xăm (`setTimeout(..., 2e3)`).
  static const shakeDuration = Duration(milliseconds: 2000);

  /// Chờ trước khi lật thẻ (`setTimeout(e, 1500)`) để thẻ xăm kịp trồi lên.
  static const revealDelay = Duration(milliseconds: 1500);

  /// Hoạt ảnh `stick-rise` 1.2s.
  static const stickRise = Duration(milliseconds: 1200);

  /// Rút đều một phần tử — tương đương `Math.floor(Math.random() * n)`.
  static int pick(Random random, int n) => (random.nextDouble() * n).floor();

  /// Một lần gieo: chỉ số quẻ và chỉ số thẻ lộc, rút độc lập.
  static ({int que, int message}) draw(Random random, {required int queCount, required int messageCount}) =>
      (que: pick(random, queCount), message: pick(random, messageCount));
}
