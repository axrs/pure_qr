import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

QrSymbol _symbolOf(String text, {required int version, ErrorCorrection ecc = .medium}) => successOf(
  encodeQR(
    text: text,
    opts: QrOpts(version: version, ecc: ecc),
  ),
);

/// Returns the number of modules of each role in [symbol].
Map<QrModuleRole, int> _countRoles(QrSymbol symbol) {
  final counts = <QrModuleRole, int>{};
  for (var y = 0; y < symbol.size; y++) {
    for (var x = 0; x < symbol.size; x++) {
      counts.update(
        symbol.roleAt(x: x, y: y),
        (n) => n + 1,
        ifAbsent: () => 1,
      );
    }
  }
  return counts;
}

/// Returns the positions of the modules of each code word.
Map<int, List<(int, int)>> _modulesOfWords(QrSymbol symbol) {
  final words = <int, List<(int, int)>>{};
  for (var y = 0; y < symbol.size; y++) {
    for (var x = 0; x < symbol.size; x++) {
      if (symbol.codeWordAt(x: x, y: y) case final word?) (words[word] ??= []).add((x, y));
    }
  }
  return words;
}

void main() {
  test('a code of version 1 has the modules of each role that the standard gives', () {
    final counts = _countRoles(_symbolOf('ROLES', version: 1));

    expect(counts, {
      QrModuleRole.finder: 3 * 49,
      QrModuleRole.separator: 3 * 15,
      QrModuleRole.timing: 10,
      QrModuleRole.format: 31,
      QrModuleRole.data: 16 * 8,
      QrModuleRole.correction: 10 * 8,
    });
  });

  test('a code of version 7 has alignment patterns, version information and remainder bits', () {
    final counts = _countRoles(_symbolOf('ROLES', version: 7));

    expect(counts[QrModuleRole.alignment], 6 * 25);
    expect(counts[QrModuleRole.version], 36);
    expect(counts[QrModuleRole.remainder] ?? 0, 0);
    expect(_countRoles(_symbolOf('ROLES', version: 2))[QrModuleRole.remainder], 7);
  });

  test('each code word has 8 modules, and the words of each block agree with blocks', () {
    final symbol = _symbolOf('BLOCKS', version: 5, ecc: .quartile);
    final words = _modulesOfWords(symbol);
    final wordsOfBlocks = List.filled(symbol.blocks.length, 0);
    for (final modules in words.values) {
      final (x, y) = modules.first;
      wordsOfBlocks[symbol.blockAt(x: x, y: y)!]++;
    }

    expect(words.values.every((modules) => modules.length == 8), isTrue);
    expect(symbol.blocks, [
      (dataWords: 15, correctionWords: 18),
      (dataWords: 15, correctionWords: 18),
      (dataWords: 16, correctionWords: 18),
      (dataWords: 16, correctionWords: 18),
    ]);
    expect(wordsOfBlocks, [for (final block in symbol.blocks) block.dataWords + block.correctionWords]);
  });

  test('the code decodes after the damage of as many words of each block as the block can repair', () {
    const text = 'https://example.com/a/long/enough/text/for/four/blocks';
    final symbol = _symbolOf(text, version: 5, ecc: .quartile);
    final code = symbol.toBitmap(border: 0);
    final damaged = List.filled(symbol.blocks.length, 0);
    for (final modules in _modulesOfWords(symbol).values) {
      final (x, y) = modules.first;
      final block = symbol.blockAt(x: x, y: y)!;
      if (damaged[block] == symbol.blocks[block].correctionWords ~/ 2) continue;
      damaged[block]++;
      for (final (mx, my) in modules) {
        code.set(
          x: mx,
          y: my,
          v: !code.get(x: mx, y: my),
        );
      }
    }

    expect(successOf(QrDecoder.decodeBitmap(code)).text, text);
  });

  test('isDark agrees with toBitmap, and a module outside the code is light, in the quiet zone', () {
    final symbol = _symbolOf('DARK', version: 2);
    final code = symbol.toBitmap(border: 0);

    for (var y = 0; y < symbol.size; y++) {
      for (var x = 0; x < symbol.size; x++) {
        expect(symbol.isDark(x: x, y: y), code.get(x: x, y: y));
      }
    }
    expect(symbol.isDark(x: -1, y: 0), isFalse);
    final outside = symbol.size;
    expect(symbol.roleAt(x: outside, y: 0), QrModuleRole.quietZone);
    expect(symbol.codeWordAt(x: 0, y: 0), isNull);
    expect(symbol.blockAt(x: 0, y: 0), isNull);
  });

  test('toBitmap adds the border, and then makes each module larger', () {
    final symbol = _symbolOf('SIZE', version: 1);

    expect(symbol.toBitmap().width, 25);
    expect(symbol.toBitmap(border: 4, scale: 3).width, 29 * 3);
    expect(symbol.toBitmap(border: -1, scale: 0).width, 21);
  });

  test('the symbol has the version, the error correction and the mask of the code', () {
    final symbol = successOf(
      encodeQR(
        text: 'MASK',
        opts: const QrOpts(version: 3, ecc: .high, mask: 6),
      ),
    );

    expect((symbol.version, symbol.ecc, symbol.mask, symbol.size), (3, ErrorCorrection.high, 6, 29));
  });
}
