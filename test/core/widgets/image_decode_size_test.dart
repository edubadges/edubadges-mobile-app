import 'package:edubadges/core/widgets/image_decode_size.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shrinks a square logo to the box', () {
    expect(
      imageDecodeSize(
        imageWidth: 400,
        imageHeight: 400,
        boxWidth: 36,
        boxHeight: 36,
      ),
      (width: 36, height: 36),
    );
  });

  test('keeps the aspect ratio when fitting inside the box', () {
    expect(
      imageDecodeSize(
        imageWidth: 216,
        imageHeight: 197,
        boxWidth: 100,
        boxHeight: 100,
      ),
      (width: 100, height: 91),
    );
  });

  test('covers the box with the shorter side', () {
    expect(
      imageDecodeSize(
        imageWidth: 400,
        imageHeight: 200,
        boxWidth: 48,
        boxHeight: 48,
        cover: true,
      ),
      (width: 96, height: 48),
    );
  });

  test('never enlarges a small image', () {
    expect(
      imageDecodeSize(
        imageWidth: 98,
        imageHeight: 20,
        boxWidth: 200,
        boxHeight: 200,
      ),
      (width: 98, height: 20),
    );
  });

  test('never returns an empty size', () {
    expect(
      imageDecodeSize(
        imageWidth: 1000,
        imageHeight: 1,
        boxWidth: 10,
        boxHeight: 10,
      ),
      (width: 10, height: 1),
    );
  });

  test('enlarges a small image to the box when asked', () {
    expect(
      imageDecodeSize(
        imageWidth: 20,
        imageHeight: 10,
        boxWidth: 72,
        boxHeight: 72,
        enlarge: true,
      ),
      (width: 72, height: 36),
    );
  });

  test('centres an image in the box on whole pixels', () {
    expect(
      centeredInBox(width: 193, height: 200, boxWidth: 200, boxHeight: 200),
      (left: 3, top: 0),
    );
  });

  test('centres an image that is larger than the box', () {
    expect(centeredInBox(width: 96, height: 48, boxWidth: 48, boxHeight: 48), (
      left: -24,
      top: 0,
    ));
  });
}
