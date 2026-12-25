import 'package:ai_chat_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Renders chat screen empty state and controls', (tester) async {
    await tester.pumpWidget(const AiChatApp());

    expect(find.text('AI Chat'), findsOneWidget);
    expect(find.text('Start a conversation'), findsOneWidget);
    expect(find.byTooltip('Attach image'), findsOneWidget);
    expect(find.byTooltip('Send message'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
