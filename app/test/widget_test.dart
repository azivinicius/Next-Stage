import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:next_stage/main.dart';

void main() {
  testWidgets('abre na tela Hoje', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: App()));
    expect(find.text('Hoje'), findsOneWidget);
  });
}
