import 'package:edubadges/app/themes.dart';
import 'package:edubadges/core/constants/assets.dart';
import 'package:edubadges/core/widgets/svg_icon.dart';
import 'package:edubadges/features/catalog/domain/entities/catalog_badge.dart';
import 'package:edubadges/features/catalog/presentation/widgets/catalog_badge_card.dart';
import 'package:edubadges/l10n/app_localizations.dart';
import 'package:edubadges/shared/domain/enums/badge_class_type.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

CatalogBadge _badge({required bool isPrivate}) => CatalogBadge(
  createdAt: DateTime(2025, 8, 22),
  name: 'English Grammar B1+',
  archived: false,
  entityId: 'badge-class-1',
  isPrivate: isPrivate,
  isMicroCredentials: false,
  badgeClassType: BadgeClassType.regular,
  issuerNameEnglish: 'Knowledge & Information',
  issuerEntityId: 'issuer-1',
  facultyEntityId: 'faculty-1',
  facultyOnBehalfOf: false,
  institutionNameEnglish: 'Rotterdam University',
  institutionEntityId: 'institution-1',
);

Future<void> _pumpCard(
  WidgetTester tester, {
  required CatalogBadge badge,
  required bool useGridTile,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: AppThemes.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: CatalogBadgeCard(badge: badge, useGridTile: useGridTile),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Finder _visibilityShield() => find.byWidgetPredicate(
  (Widget widget) =>
      widget is SvgIcon &&
      (widget.assetPath == Assets.iconLocked ||
          widget.assetPath == Assets.iconUnlocked),
);

void main() {
  // SURF-691: the catalog lists badge classes, not badges the learner holds,
  // so its cards never show the public/private shield.
  for (final bool useGridTile in <bool>[true, false]) {
    final String layout = useGridTile ? 'grid tile' : 'list row';
    for (final bool isPrivate in <bool>[true, false]) {
      final String privacy = isPrivate ? 'private' : 'public';
      testWidgets('$layout shows no lock for a $privacy badge class', (
        WidgetTester tester,
      ) async {
        await _pumpCard(
          tester,
          badge: _badge(isPrivate: isPrivate),
          useGridTile: useGridTile,
        );

        expect(find.text('English Grammar B1+'), findsOneWidget);
        expect(_visibilityShield(), findsNothing);
        expect(find.bySemanticsLabel('Badge is private'), findsNothing);
        expect(find.bySemanticsLabel('Badge is public'), findsNothing);
      });
    }
  }
}
