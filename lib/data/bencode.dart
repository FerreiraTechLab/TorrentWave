import 'dart:convert';
import 'dart:typed_data';

/// Monta um `.torrent` com o dicionário `info` contido nos dados de retomada.
///
/// Devolve `null` se os dados forem inválidos ou não tiverem metadados.
Uint8List? torrentFromResumeData(Uint8List data) {
  try {
    if (data.isEmpty || data[0] != _d) return null;
    var pos = 1;
    while (data[pos] != _e) {
      final (start, end) = _string(data, pos);
      final valueEnd = _skip(data, end);
      if (latin1.decode(data.sublist(start, end)) == 'info') {
        if (data[end] != _d) return null;
        return Uint8List.fromList([
          ...ascii.encode('d4:info'),
          ...data.sublist(end, valueEnd),
          _e,
        ]);
      }
      pos = valueEnd;
    }
  } on RangeError {
    return null;
  } on FormatException {
    return null;
  }
  return null;
}

const _d = 0x64, _e = 0x65, _i = 0x69, _l = 0x6c, _colon = 0x3a;

/// Início e fim do conteúdo da string que começa em [pos].
(int, int) _string(Uint8List data, int pos) {
  final colon = data.indexOf(_colon, pos);
  if (colon < 0) throw const FormatException('bencode');
  final length = int.parse(ascii.decode(data.sublist(pos, colon)));
  final end = colon + 1 + length;
  if (length < 0 || end > data.length) throw const FormatException('bencode');
  return (colon + 1, end);
}

/// Posição logo após o valor que começa em [pos].
int _skip(Uint8List data, int pos) {
  var depth = 0;
  do {
    switch (data[pos]) {
      case _d || _l:
        depth++;
        pos++;
      case _e:
        depth--;
        pos++;
      case _i:
        pos = data.indexOf(_e, pos) + 1;
        if (pos == 0) throw const FormatException('bencode');
      default:
        pos = _string(data, pos).$2;
    }
  } while (depth > 0);
  return pos;
}
