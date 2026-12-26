import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mantheonum/main.dart';

void main() {
  testWidgets('MantheonumApp builds offline-local-first shell without Supabase config',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MantheonumApp()));

    expect(find.byType(MantheonumApp), findsOneWidget);
  });
}
