// Luật bầu cua, port từ chunk `43h098i1sii87.js` (module 23273) của locdaunam.com.
// Thuần Dart (không import Flutter) để test được.
//
// Web chỉ có chế độ phòng online: máy chủ socket lắc xí ngầu và giữ trạng thái ván
// (waiting → rolling → result → cooldown → waiting). App chạy offline nên lớp
// [BauCuaGame] đóng luôn vai máy chủ + chủ phòng, giữ đúng các con số phía client:
// vốn 10.000 xu lộc, mức cược 100/500/1.000/5.000, thưởng (số mặt trùng + 1) × cược,
// lịch sử 10 ván. Xu lộc là điểm ảo, không lưu lại (web cũng không lưu).
import 'dart:math';

class BauCuaSymbol {
  const BauCuaSymbol(this.id, this.name, this.icon, this.image);

  final String id;
  final String name;
  final String icon;

  /// Đường dẫn trên web (`/bau_refined.png`); asset app nằm ở `assets/games/<tên file>`.
  final String image;

  String get asset => 'assets/games$image';
}

/// Thứ tự 6 cửa trên bàn (JS: mảng `K`).
const List<BauCuaSymbol> bauCuaSymbols = [
  BauCuaSymbol('nai', 'Nai', '🦌', '/nai_refined.png'),
  BauCuaSymbol('bau', 'Bầu', '🍐', '/bau_refined.png'),
  BauCuaSymbol('ga', 'Gà', '🐓', '/ga_refined.png'),
  BauCuaSymbol('ca', 'Cá', '🐟', '/ca_refined.png'),
  BauCuaSymbol('cua', 'Cua', '🦀', '/cua_refined.png'),
  BauCuaSymbol('tom', 'Tôm', '🦐', '/tom_refined.png'),
];

/// Thứ tự mặt xí ngầu khi lắc (JS: `["bau","cua","tom","ca","ga","nai"]`).
const List<String> bauCuaFaces = ['bau', 'cua', 'tom', 'ca', 'ga', 'nai'];

const int bauCuaStartBalance = 10000;
const List<int> bauCuaChips = [100, 500, 1000, 5000];
const int bauCuaDefaultChip = 100;
const int bauCuaHistoryMax = 10;
const List<String> bauCuaInitialDice = ['bau', 'bau', 'bau'];

BauCuaSymbol bauCuaSymbol(String id) => bauCuaSymbols.firstWhere((s) => s.id == id);

/// JS `J(e)`: tiền trả về khi mở đĩa. Tiền cược đã bị trừ lúc đặt, nên cửa trúng
/// `n` mặt nhận lại `(n + 1) × cược` (hoàn vốn + n lần cược); cửa trượt mất cược.
int bauCuaReward(Map<String, int> bets, List<String> dice) {
  var reward = 0;
  bets.forEach((option, amount) {
    final hits = dice.where((d) => d == option).length;
    if (hits > 0) reward += (hits + 1) * amount;
  });
  return reward;
}

/// Định dạng số kiểu `toLocaleString()` tiếng Việt: 10000 → "10.000".
String bauCuaFormat(int n) {
  final s = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write('.');
    out.write(s[i]);
  }
  return out.toString();
}

/// Trạng thái ván (tên giữ nguyên theo `gameState` của web).
enum BauCuaPhase { waiting, rolling, result, cooldown }

/// Kết quả một lần mở đĩa (JS: `{wins, reward}`).
class BauCuaOutcome {
  const BauCuaOutcome(this.dice, this.reward, {required this.hadBets});

  final List<String> dice;
  final int reward;

  /// Web chỉ hiện hộp thoại kết quả khi người chơi có đặt cược.
  final bool hadBets;
}

class BauCuaGame {
  BauCuaGame({Random? random}) : _random = random ?? Random();

  final Random _random;

  int balance = bauCuaStartBalance;
  int chip = bauCuaDefaultChip;
  BauCuaPhase phase = BauCuaPhase.waiting;
  List<String> dice = [...bauCuaInitialDice];

  /// Cược của ván hiện tại: cửa → tổng xu.
  final Map<String, int> bets = {};

  /// Kết quả các ván gần đây, mới nhất đứng đầu, tối đa [bauCuaHistoryMax].
  final List<List<String>> history = [];

  int get totalBet => bets.values.fold(0, (a, b) => a + b);

  /// Điều kiện nút cửa cược của web: đang chờ và đủ xu cho mức cược đang chọn.
  bool get canBet => phase == BauCuaPhase.waiting && balance >= chip;

  /// Hết xu để đặt mức thấp nhất và không còn cược nào trên bàn.
  bool get isBroke =>
      phase == BauCuaPhase.waiting && bets.isEmpty && balance < bauCuaChips.first;

  /// Đặt thêm một lần [chip] vào [option] (`bau_cua_place_bet`); trừ xu ngay.
  bool placeBet(String option) {
    if (!canBet) return false;
    bets[option] = (bets[option] ?? 0) + chip;
    balance -= chip;
    return true;
  }

  /// Bổ sung của app (web không có): rút toàn bộ cược khi chưa lắc, hoàn xu.
  void clearBets() {
    if (phase != BauCuaPhase.waiting) return;
    balance += totalBet;
    bets.clear();
  }

  /// Chủ phòng bấm "Lắc xí ngầu" (`bau_cua_roll`): chốt 3 mặt, chuyển sang rolling.
  bool roll() {
    if (phase != BauCuaPhase.waiting) return false;
    dice = List.generate(3, (_) => bauCuaFaces[_random.nextInt(bauCuaFaces.length)]);
    phase = BauCuaPhase.rolling;
    return true;
  }

  /// Lắc xong, chờ mở đĩa (`bau_cua_result`).
  void settle() {
    if (phase == BauCuaPhase.rolling) phase = BauCuaPhase.result;
  }

  /// "Mở đĩa kết quả" (`bau_cua_open`): trả thưởng, ghi lịch sử, sang cooldown.
  BauCuaOutcome? open() {
    if (phase != BauCuaPhase.result) return null;
    phase = BauCuaPhase.cooldown;
    final reward = bauCuaReward(bets, dice);
    if (reward > 0) balance += reward;
    history.insert(0, [...dice]);
    if (history.length > bauCuaHistoryMax) history.removeRange(bauCuaHistoryMax, history.length);
    return BauCuaOutcome([...dice], reward, hadBets: bets.isNotEmpty);
  }

  /// Dọn bàn cho ván mới (`bau_cua_reset`).
  void reset() {
    phase = BauCuaPhase.waiting;
    bets.clear();
  }

  /// Bổ sung của app: hết xu thì nhận lại vốn ban đầu (trên web tải lại trang là có lại 10.000).
  bool refill() {
    if (!isBroke) return false;
    balance = bauCuaStartBalance;
    return true;
  }

  /// Reset tiền về vốn ban đầu và dọn bàn.
  void resetBalance() {
    clearBets();
    balance = bauCuaStartBalance;
    phase = BauCuaPhase.waiting;
  }
}
