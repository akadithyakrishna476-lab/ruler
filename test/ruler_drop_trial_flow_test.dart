import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athletiq/screens/fitness/fitness_knowledge_data.dart';
import 'package:athletiq/screens/fitness/ruler_drop_screen.dart';

void main() {
  testWidgets('Ruler Drop shows instructions and ruler scale step', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: RulerDropScreen(
          uid: 'test-user',
          spec: FitnessKnowledgeData.byId('ruler_drop'),
        ),
      ),
    );

    await tester.tap(find.text('Start Test'));
    await tester.pumpAndSettle();
    expect(find.text('Ruler Scale Measurement'), findsOneWidget);
    expect(find.text('Confirm Scale & Open Camera'), findsOneWidget);
    expect(find.text('Caught ruler mark (cm)'), findsNothing);
  });
}
