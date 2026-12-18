import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:family_score/widgets/password_reset_dialog.dart';
import 'package:family_score/services/auth_service.dart';

void main() {
  testWidgets(
      'Aucun envoi automatique, confirmation unique et adresse nettoyée',
      (tester) async {
    final requests = <String>[];
    final pending = Completer<void>();
    await tester.pumpWidget(MaterialApp(
        home: PasswordResetDialog(
      email: '  test@example.org ',
      send: (address) {
        requests.add(address);
        return pending.future;
      },
    )));
    expect(requests, isEmpty);
    await tester.tap(find.text('Envoyer le lien'));
    await tester.pump();
    await tester.tap(find.text('Envoi en cours…'));
    expect(requests, ['test@example.org']);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Consulte tes e-mails'), findsOneWidget);
    expect(find.textContaining('10 caractères'), findsOneWidget);
  });

  testWidgets('Adresse vide et erreur réseau permettent de réessayer',
      (tester) async {
    var count = 0;
    await tester.pumpWidget(MaterialApp(
        home: PasswordResetDialog(
      email: '',
      send: (_) async {
        count++;
        throw const DurableAuthException(
            code: 'network-request-failed', message: 'Connexion indisponible.');
      },
    )));
    await tester.tap(find.text('Envoyer le lien'));
    await tester.pumpAndSettle();
    expect(count, 0);
    expect(find.text('Indique ton adresse e-mail.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'test@example.org');
    await tester.tap(find.text('Envoyer le lien'));
    await tester.pumpAndSettle();
    expect(count, 1);
    expect(find.text('Connexion indisponible.'), findsOneWidget);
    expect(find.text('Envoyer le lien'), findsOneWidget);
  });
}
