import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import 'http_util.dart';

/// Member dùng chung máy: token GitHub lưu dạng mã hoá bằng PIN của member,
/// nên chỉ member biết PIN mới mở được (người khác dùng máy không approve thay).
class MemberProfile {
  MemberProfile({
    required this.login,
    required this.salt,
    required this.nonce,
    required this.cipher,
    required this.mac,
  });

  final String login;
  final List<int> salt;
  final List<int> nonce;
  final List<int> cipher;
  final List<int> mac;

  Map<String, dynamic> toJson() => {
    'login': login,
    'salt': base64Encode(salt),
    'nonce': base64Encode(nonce),
    'cipher': base64Encode(cipher),
    'mac': base64Encode(mac),
  };

  static MemberProfile? fromJson(Object? m) {
    if (m is! Map) return null;
    final login = str(m['login']);
    List<int>? b(String k) {
      final v = str(m[k]);
      return v == null ? null : base64Decode(v);
    }

    final salt = b('salt'), nonce = b('nonce'), cipher = b('cipher');
    final mac = b('mac');
    if (login == null || salt == null || nonce == null) return null;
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

  static const pinLength = 6;
  static final _aes = AesGcm.with256bits();
  static Pbkdf2 _kdf(int iterations) =>
      Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256);

  /// Số vòng PBKDF2: đủ chậm để dò hết 1 triệu PIN mất nhiều ngày.
  static int iterations = 100000;

  static bool validPin(String pin) =>
      RegExp('^\\d{$pinLength}\$').hasMatch(pin);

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

  /// Trả token, hoặc null nếu PIN sai.
  static Future<String?> open(MemberProfile p, String pin) async {
    final key = await _kdf(
      iterations,
    ).deriveKeyFromPassword(password: pin, nonce: p.salt);
    try {
      final clear = await _aes.decrypt(
        SecretBox(p.cipher, nonce: p.nonce, mac: Mac(p.mac)),
        secretKey: key,
      );
      return utf8.decode(clear);
    } on SecretBoxAuthenticationError {
      return null;
    }
  }
}
