import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/widgets/app_footer.dart';

// ignore: subtype_of_sealed_class
class MockDocumentSnapshot implements DocumentSnapshot<Map<String, dynamic>> {
  final Map<String, dynamic>? _data;
  final bool _exists;

  MockDocumentSnapshot(this._data, [this._exists = true]);

  @override
  bool get exists => _exists;

  @override
  Map<String, dynamic>? data() => _data;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  group('DynamicFooterWidget Tests', () {
    testWidgets('renders default values when stream has no data or document does not exist', (tester) async {
      final controller = StreamController<DocumentSnapshot>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DynamicFooterWidget(stream: controller.stream),
          ),
        ),
      );

      // Initially no data emitted
      expect(find.text('Powered by Madhu & Rineesh'), findsOneWidget);
      expect(find.text('Alakkamuttam, Kurichar'), findsOneWidget);
      expect(find.text('+91 81290 57934'), findsOneWidget);

      // Emit non-existent document
      controller.add(MockDocumentSnapshot(null, false));
      await tester.pump();

      expect(find.text('Powered by Madhu & Rineesh'), findsOneWidget);
      expect(find.text('Alakkamuttam, Kurichar'), findsOneWidget);
      expect(find.text('+91 81290 57934'), findsOneWidget);

      await controller.close();
    });

    testWidgets('renders updated values dynamically from Firestore stream', (tester) async {
      final controller = StreamController<DocumentSnapshot>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DynamicFooterWidget(stream: controller.stream),
          ),
        ),
      );

      // Emit custom data
      controller.add(
        MockDocumentSnapshot({
          'powered_by': 'Custom Dev Team',
          'address': 'Wayanad, Kerala',
          'phone': '+91 9999999999',
        }),
      );
      await tester.pump();

      expect(find.text('Custom Dev Team'), findsOneWidget);
      expect(find.text('Wayanad, Kerala'), findsOneWidget);
      expect(find.text('+91 9999999999'), findsOneWidget);

      await controller.close();
    });

    testWidgets('renders on narrow screen (320px width) without overflowing', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final controller = StreamController<DocumentSnapshot>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DynamicFooterWidget(
              stream: controller.stream,
              padding: const EdgeInsets.all(8.0),
            ),
          ),
        ),
      );

      controller.add(
        MockDocumentSnapshot({
          'powered_by': 'Powered by Madhu & Rineesh',
          'address': 'Very Long Address Line in Wayanad, Kerala, India',
          'phone': '+91 81290 57934',
        }),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Powered by Madhu & Rineesh'), findsOneWidget);

      await controller.close();
    });

    testWidgets('AppFooter also respects dynamic footer config from Firestore stream', (tester) async {
      final controller = StreamController<DocumentSnapshot>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppFooter(stream: controller.stream),
          ),
        ),
      );

      // Default values initially
      expect(find.text('Powered by Madhu & Rineesh'), findsOneWidget);
      expect(find.text('Alakkamuttam, Kurichar'), findsOneWidget);

      // Update with custom stream event
      controller.add(
        MockDocumentSnapshot({
          'powered_by': 'Admin Updated Footer',
          'address': 'Mananthavady, Wayanad',
          'phone': '+91 9876543210',
        }),
      );
      await tester.pump();

      expect(find.text('Admin Updated Footer'), findsOneWidget);
      expect(find.text('Mananthavady, Wayanad'), findsOneWidget);
      expect(find.text('+91 9876543210'), findsOneWidget);

      await controller.close();
    });
  });
}
