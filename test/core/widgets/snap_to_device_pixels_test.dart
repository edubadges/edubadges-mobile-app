import 'package:edubadges/core/widgets/snap_to_device_pixels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const Key _contentKey = Key('content');

/// A box of [size] at [position], with snapped content in it.
Widget _snappedAt(
  Offset position, {
  required double devicePixelRatio,
  Size size = const Size(100, 100),
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: Transform.translate(
        offset: position,
        child: SizedBox.fromSize(
          size: size,
          child: SnapToDevicePixels(
            devicePixelRatio: devicePixelRatio,
            child: const SizedBox.expand(key: _contentKey),
          ),
        ),
      ),
    ),
  );
}

/// Where the content starts on screen, in device pixels.
Offset _contentInPixels(WidgetTester tester, double devicePixelRatio) {
  return tester.getTopLeft(find.byKey(_contentKey)) * devicePixelRatio;
}

void main() {
  testWidgets('moves content on a half pixel to a whole pixel', (
    WidgetTester tester,
  ) async {
    // 10.25 logical pixels is 20.5 device pixels.
    await tester.pumpWidget(
      _snappedAt(const Offset(10.25, 30.75), devicePixelRatio: 2),
    );

    expect(_contentInPixels(tester, 2), const Offset(21, 62));
  });

  testWidgets('leaves content on a whole pixel where it is', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _snappedAt(const Offset(10.5, 30), devicePixelRatio: 2),
    );

    expect(_contentInPixels(tester, 2), const Offset(21, 60));
  });

  testWidgets('snaps at a fractional device pixel ratio', (
    WidgetTester tester,
  ) async {
    // 125% zoom on a 2x screen: 11 logical pixels is 27.5 device pixels.
    await tester.pumpWidget(
      _snappedAt(const Offset(11, 13), devicePixelRatio: 2.5),
    );

    final Offset pixels = _contentInPixels(tester, 2.5);
    expect(pixels.dx, moreOrLessEquals(28));
    expect(pixels.dy, moreOrLessEquals(33));
  });

  testWidgets('snaps the centred content, not the edge of the box', (
    WidgetTester tester,
  ) async {
    // A 36 logical pixel box at 2.2 is 79.2 device pixels. Centred content of
    // 79 pixels starts 0.1 pixel in, and that is what goes on a whole pixel.
    await tester.pumpWidget(
      _snappedAt(
        const Offset(10, 10),
        devicePixelRatio: 2.2,
        size: const Size(36, 36),
      ),
    );

    final Offset pixels = _contentInPixels(tester, 2.2);
    expect(pixels.dx + 0.1, moreOrLessEquals(22));
    expect(pixels.dy + 0.1, moreOrLessEquals(22));
  });

  testWidgets('snaps again when an ancestor moves it without repainting', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _snappedAt(const Offset(10, 30), devicePixelRatio: 2),
    );
    expect(_contentInPixels(tester, 2), const Offset(20, 60));

    // Moving the Transform only moves the layer of the snapped box.
    await tester.pumpWidget(
      _snappedAt(const Offset(10.25, 30), devicePixelRatio: 2),
    );
    // The frame after the move paints the box again.
    await tester.pump();

    expect(_contentInPixels(tester, 2), const Offset(21, 60));
  });

  testWidgets('stays snapped while an ancestor keeps moving it', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _snappedAt(const Offset(10, 30), devicePixelRatio: 2),
    );

    // Only the first frame of a movement can be off the grid.
    await tester.pumpWidget(
      _snappedAt(const Offset(10.25, 30), devicePixelRatio: 2),
    );
    // From then on every frame is painted again, snapped to where it is.
    await tester.pumpWidget(
      _snappedAt(const Offset(10.75, 30), devicePixelRatio: 2),
    );
    expect(_contentInPixels(tester, 2), const Offset(22, 60));

    // With the move of the previous frame, this one would be at 22.5.
    await tester.pumpWidget(
      _snappedAt(const Offset(11, 30), devicePixelRatio: 2),
    );
    expect(_contentInPixels(tester, 2), const Offset(22, 60));

    await tester.pumpWidget(
      _snappedAt(const Offset(11.75, 30), devicePixelRatio: 2),
    );
    expect(_contentInPixels(tester, 2), const Offset(24, 60));
  });

  testWidgets('does not move scaled content', (WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: Transform.scale(
            scale: 0.9,
            child: const SizedBox(
              width: 101,
              height: 101,
              child: SnapToDevicePixels(
                devicePixelRatio: 2,
                child: SizedBox.expand(key: _contentKey),
              ),
            ),
          ),
        ),
      ),
    );

    // Scaled around its centre: 10% of 50.5 logical pixels in from the edge.
    final Offset topLeft = tester.getTopLeft(find.byKey(_contentKey));
    expect(topLeft.dx, moreOrLessEquals(5.05));
    expect(topLeft.dy, moreOrLessEquals(5.05));
  });
}
