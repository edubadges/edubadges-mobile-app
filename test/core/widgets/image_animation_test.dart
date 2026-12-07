import 'dart:typed_data';

import 'package:edubadges/core/widgets/image_animation.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _ascii(String text) => Uint8List.fromList(text.codeUnits);

/// A PNG chunk with an empty body: length, type and a dummy CRC.
List<int> _chunk(String type, [int length = 0]) => <int>[
  ...(ByteData(4)..setUint32(0, length)).buffer.asUint8List(),
  ...type.codeUnits,
  ...List<int>.filled(length, 0),
  0,
  0,
  0,
  0,
];

Uint8List _png(List<String> chunkTypes) => Uint8List.fromList(<int>[
  ..._ascii('\x89PNG\r\n\x1a\n'),
  ..._chunk('IHDR', 13),
  for (final String type in chunkTypes) ..._chunk(type),
]);

Uint8List _webp({required bool animated}) => Uint8List.fromList(<int>[
  ..._ascii('RIFF'),
  0,
  0,
  0,
  0,
  ..._ascii('WEBPVP8X'),
  10,
  0,
  0,
  0,
  animated ? 0x02 : 0x00,
  ...List<int>.filled(9, 0),
]);

void main() {
  test('treats every GIF as possibly animated', () {
    expect(mayBeAnimated(_ascii('GIF89a......')), isTrue);
  });

  test('finds the animation chunk of an APNG', () {
    expect(mayBeAnimated(_png(<String>['acTL', 'IDAT'])), isTrue);
  });

  test('sees a plain PNG as one frame', () {
    expect(mayBeAnimated(_png(<String>['IDAT', 'acTL'])), isFalse);
  });

  test('reads the animation flag of a WebP', () {
    expect(mayBeAnimated(_webp(animated: true)), isTrue);
    expect(mayBeAnimated(_webp(animated: false)), isFalse);
  });

  test('sees a JPEG and short input as one frame', () {
    expect(mayBeAnimated(Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF])), isFalse);
    expect(mayBeAnimated(Uint8List(0)), isFalse);
  });
}
