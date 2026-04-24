import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fitai/main.dart';

void main() {
  testWidgets('FitAI app starts', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FitAiApp()));
    expect(find.text('FitAI Squat Tracker'), findsOneWidget);
  });
}
