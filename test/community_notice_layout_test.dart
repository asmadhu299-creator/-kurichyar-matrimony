import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kurichiyar_matrimony/core/services/tharavadu_master_service.dart';
import 'package:kurichiyar_matrimony/features/community/models/community_post.dart';
import 'package:kurichiyar_matrimony/features/community/widgets/community_posts_section.dart';
import 'package:kurichiyar_matrimony/features/community/widgets/community_submission_card.dart';

void main() {
  for (final width in [320.0, 1024.0]) {
    testWidgets('Death notice form and card fit at ${width}px', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final name = TharavaduMasterService.cachedList.first;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              const CommunitySubmissionCard(),
              CommunityPostsSection(
                icon: Icons.campaign_outlined,
                titleKey: 'commSec1Title',
                category: 'all',
                emptyKey: 'commFeedEmpty',
                posts: [
                  CommunityPost(
                    id: 'notice',
                    category: 'obituary',
                    title: 'Death notice',
                    body: 'Notice details',
                    tharavad: name,
                    startAt: DateTime(2026, 12, 25),
                    endAt: DateTime(2027, 1, 1),
                  ),
                ],
              ),
            ]),
          ),
        ),
      ));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Obituary (Condolence)').last);
      await tester.pumpAndSettle();
      expect(find.text('Select Tharavad'), findsOneWidget);
      expect(find.textContaining('Start Date'), findsNothing);
      await tester.tap(find.text('Select Tharavad'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, name);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, name));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tharavad: $name'), findsOneWidget);
      await tester.ensureVisible(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(find.text('Publish'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
