import 'package:flutter_test/flutter_test.dart';
import 'package:task_merge/core/members.dart';

void main() {
  setUp(() => PinVault.iterations = 1000); // test nhanh

  test('PIN đúng mở được token, PIN sai thì không', () async {
    final p = await PinVault.seal(
      login: 'dane',
      token: 'ghp_abc',
      pin: '123456',
    );
    expect(await PinVault.open(p, '123456'), 'ghp_abc');
    expect(await PinVault.open(p, '654321'), isNull);
  });

  test('lưu JSON rồi đọc lại vẫn mở được', () async {
    final p = await PinVault.seal(login: 'dane', token: 'tok', pin: '000111');
    final back = MemberProfile.fromJson(p.toJson())!;
    expect(back.login, 'dane');
    expect(await PinVault.open(back, '000111'), 'tok');
  });

  test('member mới: không PIN, token lưu thẳng, đọc lại vẫn mở', () async {
    final p = MemberProfile(login: 'kain', token: 'ghp_new');
    expect(p.locked, isFalse);
    final back = MemberProfile.fromJson(p.toJson())!;
    expect(back.locked, isFalse);
    expect(await PinVault.open(back, ''), 'ghp_new');
    expect(p.toJson().containsKey('cipher'), isFalse);
  });

  test('member cũ còn PIN: mở bằng PIN cũ; sai thì không', () async {
    final old = await PinVault.seal(login: 'dane', token: 'tok6', pin: '123456');
    final back = MemberProfile.fromJson(old.toJson())!;
    expect(back.locked, isTrue);
    expect(await PinVault.open(back, '123456'), 'tok6');
    expect(await PinVault.open(back, '1'), isNull);
  });
}
