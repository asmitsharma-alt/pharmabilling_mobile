import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmabilling_mobile/presentation/widgets/double_bezel_card.dart';
import 'package:pharmabilling_mobile/presentation/widgets/haptic_pill_button.dart';
import 'package:pharmabilling_mobile/presentation/widgets/schedule_badge.dart';

void main() {
  group('Apple-Tier UI Component Tests', () {
    testWidgets('DoubleBezelCard renders child content cleanly', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DoubleBezelCard(
              child: Text('Dolo 650 Tablet'),
            ),
          ),
        ),
      );

      expect(find.text('Dolo 650 Tablet'), findsOneWidget);
    });

    testWidgets('ScheduleBadge displays appropriate category tags', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ScheduleBadge(category: 'Schedule H'),
                ScheduleBadge(category: 'Schedule H1'),
                ScheduleBadge(category: 'OTC'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('SCHEDULE H'), findsOneWidget);
      expect(find.text('SCHEDULE H1'), findsOneWidget);
      expect(find.text('OTC'), findsOneWidget);
    });

    testWidgets('HapticPillButton renders label and triggers tap', (WidgetTester tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HapticPillButton(
              label: 'Checkout Bill',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Checkout Bill'), findsOneWidget);
      await tester.tap(find.text('Checkout Bill'));
      await tester.pumpAndSettle();
      expect(tapped, true);
    });
  });
}
