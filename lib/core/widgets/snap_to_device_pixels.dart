import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Paints [child] moved by less than a device pixel, so its content starts on
/// a whole device pixel (SURF-689).
///
/// Flutter lays out in fractions of a pixel. An image that is copied to the
/// screen unfiltered and starts exactly halfway between two pixels comes out
/// with columns or rows doubled and dropped. A browser avoids that for an
/// `<img>` by snapping it to the pixel grid, which is what this does.
///
/// The child's content is taken to be centred and a whole number of device
/// pixels wide and high, as an image drawn with `BoxFit.none` is.
class SnapToDevicePixels extends SingleChildRenderObjectWidget {
  const SnapToDevicePixels({
    super.key,
    required this.devicePixelRatio,
    super.child,
  });

  final double devicePixelRatio;

  @override
  RenderSnapToDevicePixels createRenderObject(BuildContext context) {
    return RenderSnapToDevicePixels(devicePixelRatio: devicePixelRatio);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSnapToDevicePixels renderObject,
  ) {
    renderObject.devicePixelRatio = devicePixelRatio;
  }
}

class RenderSnapToDevicePixels extends RenderProxyBox {
  RenderSnapToDevicePixels({required double devicePixelRatio, RenderBox? child})
    : _devicePixelRatio = devicePixelRatio,
      super(child);

  double get devicePixelRatio => _devicePixelRatio;
  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) {
      return;
    }
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  /// The attached boxes, checked after every frame; see [_repaintIfMoved].
  static final Set<RenderSnapToDevicePixels> _attached =
      <RenderSnapToDevicePixels>{};
  static bool _watchingFrames = false;

  /// How far the child was moved when it was last painted.
  Offset _shift = Offset.zero;

  // Its own layer, so that snapping again repaints only this box.
  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _attached.add(this);
    _watchFrames();
  }

  @override
  void detach() {
    _attached.remove(this);
    super.detach();
  }

  /// An ancestor can move this box without painting it again: scrolling and
  /// route transitions only move its layer. So after every frame, each box
  /// checks whether it still sits on the pixel grid.
  static void _watchFrames() {
    if (_watchingFrames) {
      return;
    }
    _watchingFrames = true;
    SchedulerBinding.instance.addPersistentFrameCallback((Duration _) {
      if (_attached.isEmpty) {
        return;
      }
      SchedulerBinding.instance.addPostFrameCallback((Duration _) {
        for (final RenderSnapToDevicePixels box in _attached.toList()) {
          box._repaintIfMoved();
        }
      });
    });
  }

  void _repaintIfMoved() {
    if (!attached) {
      return;
    }
    final Offset moved = _computeShift() - _shift;
    if (moved.distance * devicePixelRatio > 0.01) {
      markNeedsPaint();
    }
  }

  /// The move that puts the child's content on a whole device pixel.
  Offset _computeShift() {
    if (!hasSize) {
      return Offset.zero;
    }
    final Float64List matrix = getTransformTo(null).storage;
    // Only a box that is merely moved can be snapped, not a scaled or rotated
    // one (or one that is not on screen, which has a zero matrix).
    const double tolerance = 1e-6;
    final bool onlyMoved =
        (matrix[0] - 1).abs() < tolerance &&
        (matrix[5] - 1).abs() < tolerance &&
        matrix[1].abs() < tolerance &&
        matrix[4].abs() < tolerance &&
        matrix[3].abs() < tolerance &&
        matrix[7].abs() < tolerance;
    if (!onlyMoved) {
      return Offset.zero;
    }
    return Offset(
      _snap(matrix[12], size.width),
      _snap(matrix[13], size.height),
    );
  }

  double _snap(double position, double extent) {
    // The centred content starts this far into the box, in device pixels.
    final double extentInPixels = extent * devicePixelRatio;
    final double inset = (extentInPixels - extentInPixels.roundToDouble()) / 2;
    final double start = position * devicePixelRatio + inset;
    return (start.roundToDouble() - start) / devicePixelRatio;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _shift = _computeShift();
    super.paint(context, offset + _shift);
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    transform.translateByDouble(_shift.dx, _shift.dy, 0, 1);
  }
}
