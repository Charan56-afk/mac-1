import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/widgets/pulsing_live_badge.dart';

void main() {
  testWidgets('PulsingLiveBadge renders LIVE text and badge container', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: PulsingLiveBadge(),
          ),
        ),
      ),
    );

    // Verify LIVE text is rendered
    expect(find.text('LIVE'), findsOneWidget);

    // Verify animation pumps without crashing
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('LIVE'), findsOneWidget);
  });
}
