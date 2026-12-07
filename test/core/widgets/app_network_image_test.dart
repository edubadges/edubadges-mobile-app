import 'package:edubadges/core/widgets/app_network_image.dart';
import 'package:edubadges/core/widgets/browser_resized_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const String _url = 'https://example.com/badge.png';

Future<ImageProvider<Object>> _pumpAndGetProvider(
  WidgetTester tester, {
  double? width,
  double? height,
  BoxFit? fit,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: AppNetworkImage(
          imageUrl: _url,
          width: width,
          height: height,
          fit: fit,
        ),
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
    skip: kIsWeb,
  );

  testWidgets('loads the full image when the fit fills the box', (
    WidgetTester tester,
  ) async {
    // A fit-sized decode would be scaled back up by BoxFit.cover and blur.
    final ImageProvider<Object> provider = await _pumpAndGetProvider(
      tester,
      width: 48,
      height: 48,
      fit: BoxFit.cover,
    );

    expect(provider, const NetworkImage(_url));
  }, skip: kIsWeb);

  testWidgets('lets the browser resize the image on the web (SURF-689)', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetDevicePixelRatio);

    // Flutter's web resize is unfiltered, and shrinking while painting blurs.
    final ImageProvider<Object> provider = await _pumpAndGetProvider(
      tester,
      width: 36,
      height: 36,
    );

    expect(
      provider,
      browserResizedNetworkImage(
        _url,
        boxWidth: 72,
        boxHeight: 72,
        fit: BoxFit.scaleDown,
        scale: 2.0,
      ),
    );
  }, skip: !kIsWeb);

  testWidgets('lets the browser cover the box on the web', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);

    final ImageProvider<Object> provider = await _pumpAndGetProvider(
      tester,
      width: 48,
      height: 48,
      fit: BoxFit.cover,
    );

    expect(
      provider,
      browserResizedNetworkImage(
        _url,
        boxWidth: 48,
        boxHeight: 48,
        fit: BoxFit.cover,
        scale: 1.0,
      ),
    );
  }, skip: !kIsWeb);

  testWidgets('loads the image unresized when no size is given', (
    WidgetTester tester,
  ) async {
    final ImageProvider<Object> provider = await _pumpAndGetProvider(tester);

    expect(provider, const NetworkImage(_url));
  });
}
