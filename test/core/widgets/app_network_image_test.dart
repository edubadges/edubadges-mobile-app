import 'package:edubadges/core/widgets/app_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const String _url = 'https://example.com/badge.png';

Future<ImageProvider<Object>> _pumpAndGetProvider(
  WidgetTester tester, {
  double? width,
  double? height,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: AppNetworkImage(imageUrl: _url, width: width, height: height),
      ),
    ),
  );
  return tester.widget<Image>(find.byType(Image)).image;
}

void main() {
  testWidgets(
    'decodes at display size but keeps the image aspect ratio (SURF-689)',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetDevicePixelRatio);

      final ImageProvider<Object> provider = await _pumpAndGetProvider(
        tester,
        width: 100,
        height: 100,
      );

      expect(provider, isA<ResizeImage>());
      final ResizeImage resized = provider as ResizeImage;
      expect(resized.width, 200);
      expect(resized.height, 200);
      // `exact` would stretch a non-square badge into the square box.
      expect(resized.policy, ResizeImagePolicy.fit);
      expect(resized.imageProvider, const NetworkImage(_url));
    },
  );

  testWidgets('loads the image unresized when no size is given', (
    WidgetTester tester,
  ) async {
    final ImageProvider<Object> provider = await _pumpAndGetProvider(tester);

    expect(provider, const NetworkImage(_url));
  });
}
