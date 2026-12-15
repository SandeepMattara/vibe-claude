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

  test('PIN phải đủ 6 số', () {
    expect(PinVault.validPin('123456'), isTrue);
    expect(PinVault.validPin('12345'), isFalse);
    expect(PinVault.validPin('12345a'), isFalse);
  });
}
