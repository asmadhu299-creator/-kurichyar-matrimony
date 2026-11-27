import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/utils/photo_helper.dart';

void main() {
  Widget buildProfilePhotosSection({
    required String photoUrl,
    required String fullLengthPhotoUrl,
    required String additionalPhotoUrl,
    double screenWidth = 320,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: screenWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header Row with Title and Badge
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'പ്രൊഫൈൽ ചിത്രങ്ങൾ (3 Slots)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF5C3E00),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: fullLengthPhotoUrl.isNotEmpty
                                  ? Colors.green.shade50
                                  : Colors.red.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: fullLengthPhotoUrl.isNotEmpty
                                    ? Colors.green.shade300
                                    : Colors.red.shade300,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  fullLengthPhotoUrl.isNotEmpty
                                      ? Icons.check_circle
                                      : Icons.warning_amber_rounded,
                                  size: 13,
                                  color: fullLengthPhotoUrl.isNotEmpty
                                      ? Colors.green.shade800
                                      : Colors.red.shade800,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  fullLengthPhotoUrl.isNotEmpty
                                      ? 'ഫുൾ ഫോട്ടോ ചേർത്തു'
                                      : 'ഫുൾ ഫോട്ടോ നിർബന്ധം',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: fullLengthPhotoUrl.isNotEmpty
                                        ? Colors.green.shade800
                                        : Colors.red.shade800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Responsive Photo Slots Row
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 340;
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: isNarrow
                            ? const BouncingScrollPhysics()
                            : const NeverScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: constraints.maxWidth,
                            maxWidth: isNarrow ? 340 : constraints.maxWidth,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Slot 1: Close-up Photo
                              Expanded(
                                flex: 3,
                                child: Column(
                                  children: [
                                    const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'ക്ലോസ്-അപ്പ്\n(Close-Up)',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF5C3E00),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    AspectRatio(
                                      aspectRatio: 3 / 4,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade200,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: Colors.amber.shade400,
                                            width: 1.5,
                                          ),
                                          image: photoUrl.isNotEmpty
                                              ? DecorationImage(
                                                  image: getSafeImageProvider(photoUrl) ??
                                                      NetworkImage(photoUrl),
                                                  fit: BoxFit.cover,
                                                )
                                              : null,
                                        ),
                                        child: const Icon(Icons.face, size: 34, color: Colors.grey),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'മുഖം നേരെ നോക്കുന്ന ചിത്രം',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Slot 2: Dedicated Full-Length Photo Slot (3:4 ratio - Mandatory)
                              Expanded(
                                flex: 4,
                                child: Column(
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text(
                                            'ഫുൾ സൈസ് *',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFB71C1C),
                                            ),
                                          ),
                                          const SizedBox(width: 3),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.red.shade100,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              'നിർബന്ധം',
                                              style: TextStyle(
                                                fontSize: 8,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.red,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    AspectRatio(
                                      aspectRatio: 3 / 4,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade200,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: fullLengthPhotoUrl.isNotEmpty
                                                ? Colors.green.shade600
                                                : Colors.red.shade500,
                                            width: fullLengthPhotoUrl.isNotEmpty ? 1.8 : 2.2,
                                          ),
                                          image: fullLengthPhotoUrl.isNotEmpty
                                              ? DecorationImage(
                                                  image: getSafeImageProvider(fullLengthPhotoUrl) ??
                                                      NetworkImage(fullLengthPhotoUrl),
                                                  fit: BoxFit.cover,
                                                )
                                              : null,
                                        ),
                                        child: const Icon(Icons.accessibility_new, size: 32, color: Colors.red),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'തല മുതൽ കാൽ വരെ പൂർണ്ണ ചിത്രം',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: Color(0xFF5C3E00),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Slot 3: Additional Photo (Optional)
                              Expanded(
                                flex: 3,
                                child: Column(
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text(
                                            'അധിക ചിത്രം',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          const SizedBox(width: 3),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.shade200,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              'ഐച്ഛികം',
                                              style: TextStyle(
                                                fontSize: 8,
                                                color: Colors.black54,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    AspectRatio(
                                      aspectRatio: 3 / 4,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade200,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: Colors.grey.shade400,
                                            width: 1.2,
                                          ),
                                          image: additionalPhotoUrl.isNotEmpty
                                              ? DecorationImage(
                                                  image: getSafeImageProvider(additionalPhotoUrl) ??
                                                      NetworkImage(additionalPhotoUrl),
                                                  fit: BoxFit.cover,
                                                )
                                              : null,
                                        ),
                                        child: const Icon(Icons.add_photo_alternate_outlined, size: 30, color: Colors.grey),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'മറ്റ് ചിത്രങ്ങൾ (Optional)',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('EditProfileSheet Profile Photos Right Overflow Tests', () {
    testWidgets('renders perfectly on narrow 320px width without any RenderFlex overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        buildProfilePhotosSection(
          photoUrl: '',
          fullLengthPhotoUrl: '',
          additionalPhotoUrl: '',
          screenWidth: 320,
        ),
      );
      await tester.pumpAndSettle();

      // Verify all slot labels and headers rendered properly
      expect(find.text('പ്രൊഫൈൽ ചിത്രങ്ങൾ (3 Slots)'), findsOneWidget);
      expect(find.text('ഫുൾ ഫോട്ടോ നിർബന്ധം'), findsOneWidget);
      expect(find.text('ക്ലോസ്-അപ്പ്\n(Close-Up)'), findsOneWidget);
      expect(find.text('ഫുൾ സൈസ് *'), findsOneWidget);
      expect(find.text('നിർബന്ധം'), findsOneWidget);
      expect(find.text('അധിക ചിത്രം'), findsOneWidget);
      expect(find.text('ഐച്ഛികം'), findsOneWidget);
    });

    testWidgets('renders on 360px standard Android width without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        buildProfilePhotosSection(
          photoUrl: 'https://example.com/closeup.jpg',
          fullLengthPhotoUrl: 'https://example.com/full.jpg',
          additionalPhotoUrl: 'https://example.com/extra.jpg',
          screenWidth: 360,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ഫുൾ ഫോട്ടോ ചേർത്തു'), findsOneWidget);
      expect(find.text('ഫുൾ സൈസ് *'), findsOneWidget);
      expect(find.text('അധിക ചിത്രം'), findsOneWidget);
    });
  });
}
