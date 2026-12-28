import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torrentwave/data/bencode.dart';

Uint8List b(String s) => Uint8List.fromList(latin1.encode(s));

void main() {
  test('extrai o info ignorando os campos aninhados anteriores', () {
    final out = torrentFromResumeData(
      b('d1:ad4:infoi1ee1:bli1e2:xye4:infod4:name3:isoe1:z0:e'),
    );
    expect(latin1.decode(out!), 'd4:infod4:name3:isoee');
  });

  test('devolve null para dados sem info, truncados ou inválidos', () {
    for (final s in [
      '',
      'x',
      'd1:ai1ee',
      'd4:infod4:na',
      'd9:x',
      'd1:ai1',
      'd4:info3:abce',
    ]) {
      expect(torrentFromResumeData(b(s)), isNull, reason: s);
    }
  });
}
