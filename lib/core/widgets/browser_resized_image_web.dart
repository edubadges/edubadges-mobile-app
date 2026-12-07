import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui_web' as ui_web;

import 'package:edubadges/core/widgets/image_animation.dart';
import 'package:edubadges/core/widgets/image_decode_size.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:web/web.dart' as web;

/// Loads [url] already resized by the browser to the device pixels it is
/// drawn at, so Flutter can draw it 1:1 (SURF-689).
///
/// Flutter's web renderers shrink a large image badly while drawing it: skwasm
/// samples a 400 px logo shown at 36 px without mipmaps, so outlines break up
/// and small text becomes unreadable, and CanvasKit's trilinear filter turns it
/// soft. The browser's own high-quality resize is the one an `<img>` tag gets,
/// so the image is resized there instead.
///
/// [fit] is `BoxFit.contain`, `BoxFit.cover` or `BoxFit.scaleDown`, the fit
/// the image is drawn with in a box of [boxWidth] x [boxHeight] device pixels.
ImageProvider<Object> browserResizedNetworkImage(
  String url, {
  required int boxWidth,
  required int boxHeight,
  required BoxFit fit,
  required double scale,
}) {
  return BrowserResizedNetworkImage(
    url,
    boxWidth: boxWidth,
    boxHeight: boxHeight,
    fit: fit,
    scale: scale,
  );
}

@immutable
class BrowserResizedNetworkImage
    extends ImageProvider<BrowserResizedNetworkImage> {
  const BrowserResizedNetworkImage(
    this.url, {
    required this.boxWidth,
    required this.boxHeight,
    required this.fit,
    required this.scale,
  });

  final String url;

  /// The box the image is drawn in, in device pixels.
  final int boxWidth;
  final int boxHeight;

  /// How the image is drawn in the box: `contain`, `cover` or `scaleDown`.
  final BoxFit fit;

  /// The device pixel ratio, so the decoded image has its drawn logical size.
  final double scale;

  @override
  Future<BrowserResizedNetworkImage> obtainKey(
    ImageConfiguration configuration,
  ) {
    return SynchronousFuture<BrowserResizedNetworkImage>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    BrowserResizedNetworkImage key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: key._loadCodec(decode),
      scale: key.scale,
      debugLabel: key.url,
      informationCollector: () => <DiagnosticsNode>[
        DiagnosticsProperty<ImageProvider>('Image provider', this),
        DiagnosticsProperty<BrowserResizedNetworkImage>('Image key', key),
      ],
    );
  }

  /// The device pixels an image of this size is drawn at with [fit].
  ({int width, int height}) _drawnSize(int imageWidth, int imageHeight) {
    if (fit == BoxFit.scaleDown) {
      // Never drawn larger than its natural size: one image pixel per logical
      // pixel, so [scale] device pixels.
      return imageDecodeSize(
        imageWidth: math.max(1, (imageWidth * scale).round()),
        imageHeight: math.max(1, (imageHeight * scale).round()),
        boxWidth: boxWidth,
        boxHeight: boxHeight,
      );
    }
    return imageDecodeSize(
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      boxWidth: boxWidth,
      boxHeight: boxHeight,
      cover: fit == BoxFit.cover,
      enlarge: true,
    );
  }

  Future<ui.Codec> _loadCodec(ImageDecoderCallback decode) async {
    final web.Response response = await web.window.fetch(url.toJS).toDart;
    if (!response.ok) {
      throw NetworkImageLoadException(
        statusCode: response.status,
        uri: Uri.parse(url),
      );
    }
    final web.Blob blob = await response.blob().toDart;
    final Uint8List bytes = (await blob.arrayBuffer().toDart).toDart
        .asUint8List();

    // A bitmap holds only the first frame, so animations are decoded by
    // Flutter and only their frames are resized.
    if (mayBeAnimated(bytes)) {
      final ui.Codec codec = await decode(
        await ui.ImmutableBuffer.fromUint8List(bytes),
      );
      if (codec.frameCount > 1) {
        return _ResizedFramesCodec(codec, _drawnSize);
      }
      codec.dispose();
    }

    final web.ImageBitmap? resized = await _resizeInBrowser(blob);
    if (resized == null) {
      // A format the browser cannot turn into a bitmap: decode it the way
      // NetworkImage would.
      return _ResizedFramesCodec(
        await decode(await ui.ImmutableBuffer.fromUint8List(bytes)),
        _drawnSize,
      );
    }
    return _SingleFrameCodec(await ui_web.createImageFromImageBitmap(resized));
  }

  Future<web.ImageBitmap?> _resizeInBrowser(web.Blob blob) async {
    final web.ImageBitmap original;
    try {
      original = await web.window
          .createImageBitmap(
            blob,
            web.ImageBitmapOptions(premultiplyAlpha: 'premultiply'),
          )
          .toDart;
    } catch (_) {
      return null;
    }

    final ({int width, int height}) size = _drawnSize(
      original.width,
      original.height,
    );
    if (size.width == original.width && size.height == original.height) {
      return original;
    }
    try {
      return await web.window
          .createImageBitmap(
            original,
            web.ImageBitmapOptions(
              resizeWidth: size.width,
              resizeHeight: size.height,
              resizeQuality: 'high',
              premultiplyAlpha: 'premultiply',
            ),
          )
          .toDart;
    } finally {
      original.close();
    }
  }

  @override
  bool operator ==(Object other) {
    return other is BrowserResizedNetworkImage &&
        other.url == url &&
        other.boxWidth == boxWidth &&
        other.boxHeight == boxHeight &&
        other.fit == fit &&
        other.scale == scale;
  }

  @override
  int get hashCode => Object.hash(url, boxWidth, boxHeight, fit, scale);

  @override
  String toString() =>
      '${objectRuntimeType(this, 'BrowserResizedNetworkImage')}'
      '("$url", ${boxWidth}x$boxHeight, fit: ${fit.name}, scale: $scale)';
}

/// A codec for one image that is already decoded.
class _SingleFrameCodec implements ui.Codec {
  _SingleFrameCodec(this._image);

  ui.Image? _image;

  @override
  int get frameCount => 1;

  @override
  int get repetitionCount => 0;

  @override
  Future<ui.FrameInfo> getNextFrame() async {
    final ui.Image? image = _image;
    if (image == null) {
      throw StateError('The codec has been disposed.');
    }
    return _Frame(image.clone());
  }

  @override
  void dispose() {
    _image?.dispose();
    _image = null;
  }
}

/// Resizes every frame of [_codec] to the size it is drawn at, so frames
/// that the browser could not resize are still drawn 1:1.
class _ResizedFramesCodec implements ui.Codec {
  _ResizedFramesCodec(this._codec, this._sizeFor);

  final ui.Codec _codec;
  final ({int width, int height}) Function(int width, int height) _sizeFor;

  @override
  int get frameCount => _codec.frameCount;

  @override
  int get repetitionCount => _codec.repetitionCount;

  @override
  Future<ui.FrameInfo> getNextFrame() async {
    final ui.FrameInfo frame = await _codec.getNextFrame();
    final ui.Image image = frame.image;
    final ({int width, int height}) size = _sizeFor(image.width, image.height);
    if (size.width == image.width && size.height == image.height) {
      return frame;
    }
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, size.width.toDouble(), size.height.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final ui.Picture picture = recorder.endRecording();
    try {
      return _Frame(
        await picture.toImage(size.width, size.height),
        frame.duration,
      );
    } finally {
      picture.dispose();
      image.dispose();
    }
  }

  @override
  void dispose() => _codec.dispose();
}

class _Frame implements ui.FrameInfo {
  _Frame(this.image, [this.duration = Duration.zero]);

  @override
  final ui.Image image;

  @override
  final Duration duration;
}
