import 'dart:math' as math;

/// The pixel size to decode an image at so it is drawn 1:1 in a box.
///
/// The result keeps the image's aspect ratio. Without [cover] the image fits
/// inside the box, as with `BoxFit.contain`; with [cover] it covers the box,
/// as with `BoxFit.cover`. The result is never larger than the image itself,
/// unless [enlarge] is set.
({int width, int height}) imageDecodeSize({
  required int imageWidth,
  required int imageHeight,
  required int boxWidth,
  required int boxHeight,
  bool cover = false,
  bool enlarge = false,
}) {
  final double widthScale = boxWidth / imageWidth;
  final double heightScale = boxHeight / imageHeight;
  final double fitScale = cover
      ? math.max(widthScale, heightScale)
      : math.min(widthScale, heightScale);
  final double scale = enlarge ? fitScale : math.min(1, fitScale);
  return (
    width: math.max(1, (imageWidth * scale).round()),
    height: math.max(1, (imageHeight * scale).round()),
  );
}

/// Where an image of [width] x [height] pixels starts in a box when it is
/// centred on whole pixels. Negative when the image is larger than the box.
({int left, int top}) centeredInBox({
  required int width,
  required int height,
  required int boxWidth,
  required int boxHeight,
}) {
  return (
    left: ((boxWidth - width) / 2).floor(),
    top: ((boxHeight - height) / 2).floor(),
  );
}
