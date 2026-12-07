import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui_web' as ui_web;

import 'package:edubadges/core/widgets/image_decode_size.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:web/web.dart' as web;

/// Loads [url] already resized by the browser to [boxWidth] x [boxHeight]
/// device pixels, so Flutter draws it 1:1 (SURF-689).
///
/// Flutter's web renderers shrink a large image with trilinear mipmapping
/// (`FilterQuality.medium`), which turns a 400 px logo shown at 36 px soft.
/// `FilterQuality.high` uses a cubic filter without mipmaps, which aliases.
/// The browser's own high-quality resize is the one an `<img>` tag gets, so the
/// image is resized there instead.
ImageProvider<Object> browserResizedNetworkImage(
  String url, {
  required int boxWidth,
  required int boxHeight,
  required bool cover,
  required double scale,
}) {
  return BrowserResizedNetworkImage(
    url,
    boxWidth: boxWidth,
    boxHeight: boxHeight,
    cover: cover,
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
    required this.cover,
    required this.scale,
  });

  final String url;

  /// The box the image is drawn in, in device pixels.
  final int boxWidth;
  final int boxHeight;

  /// Whether the image covers the box (`BoxFit.cover`) rather than fitting
  /// inside it.
  final bool cover;

  /// The device pixel ratio, so the decoded image has the box's logical size.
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

  Future<ui.Codec> _loadCodec(ImageDecoderCallback decode) async {
    final web.Response response = await web.window.fetch(url.toJS).toDart;
    if (!response.ok) {
      throw NetworkImageLoadException(
        statusCode: response.status,
        uri: Uri.parse(url),
      );
    }
    final web.Blob blob = await response.blob().toDart;

    final web.ImageBitmap? resized = await _resizeInBrowser(blob);
    if (resized == null) {
      // An animated GIF, or a format the browser cannot turn into a bitmap:
      // decode it the way NetworkImage would.
      final ByteBuffer bytes = (await blob.arrayBuffer().toDart).toDart;
      return decode(
        await ui.ImmutableBuffer.fromUint8List(bytes.asUint8List()),
      );
    }
    return _SingleFrameCodec(await ui_web.createImageFromImageBitmap(resized));
  }

  Future<web.ImageBitmap?> _resizeInBrowser(web.Blob blob) async {
    // A bitmap holds only the first frame, so GIFs keep their animation.
    if (blob.type == 'image/gif') {
      return null;
    }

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

    final ({int width, int height}) size = imageDecodeSize(
      imageWidth: original.width,
      imageHeight: original.height,
      boxWidth: boxWidth,
      boxHeight: boxHeight,
      cover: cover,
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
        other.cover == cover &&
        other.scale == scale;
  }

  @override
  int get hashCode => Object.hash(url, boxWidth, boxHeight, cover, scale);

  @override
  String toString() =>
      '${objectRuntimeType(this, 'BrowserResizedNetworkImage')}'
      '("$url", ${boxWidth}x$boxHeight, cover: $cover, scale: $scale)';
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

class _Frame implements ui.FrameInfo {
  _Frame(this.image);

  @override
  final ui.Image image;

  @override
  Duration get duration => Duration.zero;
}
