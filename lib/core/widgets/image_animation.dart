import 'dart:typed_data';

/// Whether [bytes] may hold an animated image: any GIF, an animated PNG
/// (APNG) or an animated WebP.
///
/// Other formats, and PNG and WebP files without animation, hold one frame.
bool mayBeAnimated(Uint8List bytes) {
  if (_startsWith(bytes, 0, 'GIF8')) {
    return true;
  }
  if (_startsWith(bytes, 0, '\x89PNG\r\n\x1a\n')) {
    return _isAnimatedPng(bytes);
  }
  if (_startsWith(bytes, 0, 'RIFF') && _startsWith(bytes, 8, 'WEBP')) {
    // The extended format's header has the animation flag (bit 1).
    return _startsWith(bytes, 12, 'VP8X') &&
        bytes.length > 20 &&
        bytes[20] & 0x02 != 0;
  }
  return false;
}

/// An APNG has an `acTL` chunk before its first `IDAT` chunk.
bool _isAnimatedPng(Uint8List bytes) {
  final ByteData data = ByteData.sublistView(bytes);
  int offset = 8;
  while (offset + 8 <= bytes.length) {
    final int length = data.getUint32(offset);
    if (_startsWith(bytes, offset + 4, 'acTL')) {
      return true;
    }
    if (_startsWith(bytes, offset + 4, 'IDAT')) {
      return false;
    }
    // Length, type, data and CRC.
    offset += 12 + length;
  }
  return false;
}

bool _startsWith(Uint8List bytes, int offset, String ascii) {
  if (offset + ascii.length > bytes.length) {
    return false;
  }
  for (int i = 0; i < ascii.length; i++) {
    if (bytes[offset + i] != ascii.codeUnitAt(i)) {
      return false;
    }
  }
  return true;
}
