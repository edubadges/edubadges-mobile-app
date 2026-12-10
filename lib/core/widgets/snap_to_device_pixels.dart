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

  /// Where this box was on screen at the last check after a frame.
  Offset? _position;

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
  /// checks whether it was moved, and if so paints again in the next frame.
  /// While it keeps moving it is painted every frame, snapped to where it is
  /// in that frame; only the first frame of a movement can be off the grid.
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
    final ({Offset? position, Offset shift}) placement = _placement();
    final bool moved = placement.position != _position;
    _position = placement.position;
    final Offset offGrid = placement.shift - _shift;
    if (moved || offGrid.distance * devicePixelRatio > 0.01) {
      markNeedsPaint();
    }
  }

  /// Where this box is on screen, and the move that puts the child's content
  /// on a whole device pixel there.
  ///
  /// The position is null for a box that cannot be snapped: one that is scaled
  /// or rotated, or not on screen (which has a zero matrix).
  ({Offset? position, Offset shift}) _placement() {
    if (!hasSize) {
      return (position: null, shift: Offset.zero);
    }
    final Float64List matrix = getTransformTo(null).storage;
    const double tolerance = 1e-6;
    final bool onlyMoved =
        (matrix[0] - 1).abs() < tolerance &&
        (matrix[5] - 1).abs() < tolerance &&
        matrix[1].abs() < tolerance &&
        matrix[4].abs() < tolerance &&
        matrix[3].abs() < tolerance &&
        matrix[7].abs() < tolerance;
    if (!onlyMoved) {
      return (position: null, shift: Offset.zero);
    }
    return (
      position: Offset(matrix[12], matrix[13]),
      shift: Offset(
        _snap(matrix[12], size.width),
        _snap(matrix[13], size.height),
      ),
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
    final ({Offset? position, Offset shift}) placement = _placement();
    // Only the check after a frame updates a known position. Updating it here
    // would hide a movement from that check, and a box that moves every frame
    // would be painted only every other frame.
    _position ??= placement.position;
    _shift = placement.shift;
    super.paint(context, offset + _shift);
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    transform.translateByDouble(_shift.dx, _shift.dy, 0, 1);
  }
}
