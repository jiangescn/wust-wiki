import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/foundation/totp.dart';

String base32(String source) {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  var buffer = 0, bits = 0;
  final out = StringBuffer();
  for (final byte in source.codeUnits) {
    buffer = (buffer << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      out.write(alphabet[(buffer >> bits) & 31]);
      buffer &= (1 << bits) - 1;
    }
  }
  if (bits > 0) out.write(alphabet[(buffer << (5 - bits)) & 31]);
  return out.toString();
}

void main() {
  test('RFC 6238 published vectors for all three algorithms', () {
    final secrets = [
      '12345678901234567890',
      '12345678901234567890123456789012',
      '1234567890123456789012345678901234567890123456789012345678901234',
    ];
    const algorithms = ['SHA1', 'SHA256', 'SHA512'];
    const vectors = [
      [59, '94287082', '46119246', '90693936'],
      [1111111109, '07081804', '68084774', '25091201'],
      [1111111111, '14050471', '67062674', '99943326'],
      [1234567890, '89005924', '91819424', '93441116'],
      [2000000000, '69279037', '90698825', '38618901'],
      [20000000000, '65353130', '77737706', '47863826'],
    ];
    for (var i = 0; i < algorithms.length; i++) {
      final credential = TotpCredential.parse(
        'otpauth://totp/Test?secret=${base32(secrets[i])}&algorithm=${algorithms[i]}&digits=8',
      );
      for (final vector in vectors) {
        expect(
          credential.codeAt(
            DateTime.fromMillisecondsSinceEpoch(
              (vector[0] as int) * 1000,
              isUtc: true,
            ),
          ),
          vector[i + 1],
        );
      }
    }
  });

  test('default school format uses six digits and a 30 second window', () {
    final credential = TotpCredential.parse(
      'otpauth://totp/Test:student?secret=${base32('12345678901234567890')}&issuer=Test',
    );
    final instant = DateTime.fromMillisecondsSinceEpoch(59000, isUtc: true);
    expect(credential.codeAt(instant), '287082');
    expect(credential.codeAt(instant.toLocal()), '287082');
    expect(credential.nextPeriod(instant).millisecondsSinceEpoch, 60000);
    expect(
      credential.codeAt(instant.add(const Duration(milliseconds: 999))),
      '287082',
    );
    expect(
      credential.codeAt(instant.add(const Duration(seconds: 1))),
      isNot('287082'),
    );
    expect(credential.toString(), isNot(contains('student')));
    expect(
      credential.toString(),
      isNot(contains(base32('12345678901234567890'))),
    );
  });

  test(
    'malformed enrollment never falls back to another algorithm or leaks URI',
    () {
      for (final source in [
        'https://example.com/?secret=MY',
        'otpauth://hotp/Test?secret=MY',
        'otpauth://totp@evil/Test?secret=MY',
        'otpauth://totp/Test?secret=MY&secret=MY',
        'otpauth://totp/Test?secret=MY&algorithm=MD5',
        'otpauth://totp/Test?secret=MY&digits=5',
        'otpauth://totp/Test?secret=MY&period=0',
        'otpauth://totp/Test?secret=1!invalid',
        'otpauth://totp/Test?secret=MZ',
        'otpauth://totp/Test?secret=MY=',
        'otpauth://totp/Test?secret=',
        'otpauth://totp/Test?secret=%FF',
      ]) {
        expect(
          () => TotpCredential.parse(source),
          throwsA(
            isA<FormatException>()
                .having((e) => e.source, 'source', isNull)
                .having(
                  (e) => e.toString(),
                  'message',
                  isNot(contains('secret=')),
                ),
          ),
        );
      }
    },
  );

  test('valid base32 padding and lowercase are accepted', () {
    final first = TotpCredential.parse('otpauth://totp/Test?secret=my======');
    final second = TotpCredential.parse('otpauth://totp/Test?secret=MY');
    expect(first.codeAt(DateTime.utc(2026)), second.codeAt(DateTime.utc(2026)));
  });
}
