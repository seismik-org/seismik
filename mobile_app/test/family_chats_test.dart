import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seismik/data/models/family_circle.dart';
import 'package:seismik/presentation/screens/family_chats_screen.dart';
import 'package:seismik/services/api_client.dart';

class ChatApi extends ApiClient {
  final sent = <Map<String, dynamic>>[];
  @override
  Future<Map<String, dynamic>> fetchFamilyMessages(
    String senderId, {
    String? recipientId,
  }) async => {
    'circle_id': 'test-circle-1',
    'recipient_id': recipientId,
    'messages': [
      {
        'sender_id': 'aaaaaaaaaaaaaaaa',
        'recipient_id': recipientId == null ? null : senderId,
        'display_name': 'Ana',
        'text': recipientId == null ? 'Hola grupo' : 'Hola en privado',
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'expires_at': DateTime.now()
            .add(const Duration(hours: 24))
            .toUtc()
            .toIso8601String(),
      },
    ],
  };
  @override
  Future<void> sendFamilyMessage(Map<String, dynamic> message) async {
    sent.add(Map.of(message));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Widget host(ChatApi api, FamilyMember? peer) => MaterialApp(
    home: FamilyConversationScreen(
      api: api,
      uid: 'test-account',
      circleId: 'test-circle-1',
      senderId: '1234567890abcdef',
      title: peer == null ? 'Mi familia' : 'Ana',
      peer: peer,
    ),
  );

  testWidgets('group chat shows bubbles and sends to the whole circle', (
    tester,
  ) async {
    final api = ChatApi();
    await tester.pumpWidget(host(api, null));
    await tester.pumpAndSettle();
    expect(find.text('Hola grupo'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Llego en 10');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(api.sent.single['text'], 'Llego en 10');
    expect(api.sent.single.containsKey('recipient_id'), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    api.close();
  });

  testWidgets('private chat only shows and targets that person', (
    tester,
  ) async {
    final api = ChatApi();
    final ana = FamilyMember.fromMap({
      'member_id': 'aaaaaaaaaaaaaaaa',
      'display_name': 'Ana',
    });
    await tester.pumpWidget(host(api, ana));
    await tester.pumpAndSettle();
    expect(find.text('Hola en privado'), findsOneWidget);
    expect(find.text('Hola grupo'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Te espero aquí');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(api.sent.single['recipient_id'], 'aaaaaaaaaaaaaaaa');
    await tester.pumpWidget(const SizedBox.shrink());
    api.close();
  });
}
