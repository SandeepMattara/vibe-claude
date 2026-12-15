import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import 'http_util.dart';

/// Member dùng chung máy. Token GitHub nằm trong kho bảo mật của máy
/// (danh sách member lưu qua [Store] = Keychain / Keystore), không cần PIN
/// (người dùng bỏ PIN 2026-12-15). Member thêm khi còn PIN thì token vẫn
/// mã hoá bằng PIN cũ ([locked]) cho tới lần mở đầu tiên, khi đó chuyển sang
/// lưu thẳng.
class MemberProfile {
  MemberProfile({
    required this.login,
    this.token,
    this.salt,
    this.nonce,
    this.cipher,
    this.mac,
  });

  final String login;

  /// Token khi đã bỏ PIN; null với member cũ còn khoá bằng PIN.
  final String? token;

  final List<int>? salt;
  final List<int>? nonce;
  final List<int>? cipher;
  final List<int>? mac;

  /// Còn khoá bằng PIN cũ (chưa chuyển).
  bool get locked => token == null;

  Map<String, dynamic> toJson() => {
    'login': login,
    if (token != null) 'token': token,
    if (token == null) ...{
      'salt': base64Encode(salt!),
      'nonce': base64Encode(nonce!),
      'cipher': base64Encode(cipher!),
      'mac': base64Encode(mac!),
    },
  };

  static MemberProfile? fromJson(Object? m) {
    if (m is! Map) return null;
    final login = str(m['login']);
    if (login == null) return null;
    final token = str(m['token']);
    if (token != null && token.isNotEmpty) {
      return MemberProfile(login: login, token: token);
    }
    List<int>? b(String k) {
      final v = str(m[k]);
      return v == null ? null : base64Decode(v);
    }

    final salt = b('salt'), nonce = b('nonce'), cipher = b('cipher');
    final mac = b('mac');
    if (salt == null || nonce == null) return null;
    if (cipher == null || mac == null) return null;
    return MemberProfile(
      login: login,
      salt: salt,
      nonce: nonce,
      cipher: cipher,
      mac: mac,
    );
  }
}

class PinVault {
  PinVault._();

  /// PIN cũ của member thêm trước khi bỏ PIN: tối đa 6 số.
  static const maxPinLength = 6;
  static final _aes = AesGcm.with256bits();
  static Pbkdf2 _kdf(int iterations) =>
      Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256);

  /// Số vòng PBKDF2 (làm chậm việc dò PIN 6 số của member cũ).
  static int iterations = 100000;

  /// Chỉ còn dùng cho test (dựng member cũ); member mới không có PIN.
  static Future<MemberProfile> seal({
    required String login,
    required String token,
    required String pin,
  }) async {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final key = await _kdf(
      iterations,
    ).deriveKeyFromPassword(password: pin, nonce: salt);
    final box = await _aes.encrypt(utf8.encode(token), secretKey: key);
    return MemberProfile(
      login: login,
      salt: salt,
      nonce: box.nonce,
      cipher: box.cipherText,
      mac: box.mac.bytes,
    );
  }

  /// Token của member cũ còn khoá bằng PIN; null nếu PIN sai.
  static Future<String?> open(MemberProfile p, String pin) async {
    if (!p.locked) return p.token;
    final key = await _kdf(
      iterations,
    ).deriveKeyFromPassword(password: pin, nonce: p.salt!);
    try {
      final clear = await _aes.decrypt(
        SecretBox(p.cipher!, nonce: p.nonce!, mac: Mac(p.mac!)),
        secretKey: key,
      );
      return utf8.decode(clear);
    } on SecretBoxAuthenticationError {
      return null;
    }
  }
}
