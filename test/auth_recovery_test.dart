import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:roleap/main.dart';

import 'support/fake_auth.dart';

void main() {
  late FakeAuth service;
  setUp(() => service = FakeAuth());
  // ==========================================================
  // OUTILS COMMUNS AUX TESTS
  // ==========================================================

  Future<void> tapText(WidgetTester tester, String label) async {
    final target = find.text(label);

    expect(target, findsOneWidget);

    await tester.ensureVisible(target);
    await tester.pumpAndSettle();

    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> openRecovery(WidgetTester tester) async {
    await tester.pumpWidget(
      RoLeapApp(service: service, links: service.links.stream),
    );
    await tester.pumpAndSettle();

    await tapText(tester, 'Se connecter');
    await tapText(tester, 'Mot de passe oublié ?');

    await tester.enterText(
      find.byType(TextFormField).first,
      'test@example.com',
    );

    await tester.pumpAndSettle();

    await tapText(tester, 'Recevoir le lien');
  }

  // ==========================================================
  // TEST 5 — CORRECTION DE L'ADRESSE
  // ==========================================================

  testWidgets('L’adresse de récupération peut être corrigée', (tester) async {
    await openRecovery(tester);

    expect(find.text('Vérifiez vos e-mails'), findsOneWidget);

    expect(find.text('test@example.com'), findsOneWidget);

    await tapText(tester, 'Modifier');

    expect(find.text('Recevoir le lien'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'correction@example.com',
    );

    await tester.pumpAndSettle();

    await tapText(tester, 'Recevoir le lien');

    expect(find.text('correction@example.com'), findsOneWidget);

    expect(find.text('Renvoyer le lien dans 60 s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    await tapText(tester, 'Renvoyer le lien');
    expect(service.sent, 3);

    expect(find.text('Demande envoyée. Vérifiez vos e-mails.'), findsOneWidget);
  });

  // ==========================================================
  // TEST 6 — CONFIRMATION ET RETOUR EN MODE SOMBRE
  // ==========================================================

  testWidgets('La récupération contrôle les deux saisies', (tester) async {
    // Vérifier également le fonctionnement du thème sombre.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;

    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await openRecovery(tester);

    service.links.add(FakeAuth.callback);
    await tester.pumpAndSettle();

    expect(find.text('Confirmer le mot de passe'), findsOneWidget);

    expect(find.byType(TextFormField), findsNWidgets(2));

    // Deux valeurs fictives différentes.
    await tester.enterText(
      find.byType(TextFormField).first,
      'saisie-fictive-A',
    );

    await tester.enterText(find.byType(TextFormField).last, 'saisie-fictive-B');

    await tester.pumpAndSettle();

    await tapText(tester, 'Enregistrer le mot de passe');

    expect(
      find.text('Les mots de passe ne correspondent pas.'),
      findsOneWidget,
    );

    // Corriger la seconde saisie.
    await tester.enterText(find.byType(TextFormField).last, 'saisie-fictive-A');

    await tester.pumpAndSettle();

    await tapText(tester, 'Enregistrer le mot de passe');

    expect(find.text('Mot de passe modifié. Connectez-vous.'), findsOneWidget);

    // Vérifier que seule l'adresse est conservée.
    final email = tester.widget<TextFormField>(
      find.byType(TextFormField).first,
    );

    final password = tester.widget<TextFormField>(
      find.byType(TextFormField).last,
    );

    expect(email.controller?.text, 'test@example.com');
    expect(password.controller?.text, isEmpty);

    // Le retour doit retrouver Bienvenue.
    final back = find.byTooltip('Retour');

    await tester.ensureVisible(back);
    await tester.pumpAndSettle();

    await tester.tap(back);
    await tester.pumpAndSettle();

    expect(find.text('Créer mon compte'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
  });

  // ==========================================================
  // TESTS 7 ET 8 — ANNULATION DES FOURNISSEURS
  // ==========================================================

  for (final provider in ['Google', 'Apple']) {
    testWidgets('Annulation $provider sans création de session', (
      tester,
    ) async {
      await tester.pumpWidget(
        RoLeapApp(service: service, links: service.links.stream),
      );
      await tester.pumpAndSettle();

      await tapText(tester, 'Se connecter');

      await tapText(tester, 'Continuer avec $provider');

      await tapText(tester, 'Continuer');
      expect(service.opened?.label, provider);
      await tapText(tester, 'Annuler la connexion');
      expect(service.cancellations, 1);

      expect(find.text('Connexion avec $provider annulée.'), findsOneWidget);

      // Tous les moyens d'accès doivent rester disponibles.
      expect(find.text('Continuer avec Google'), findsOneWidget);

      expect(find.text('Continuer avec Apple'), findsOneWidget);

      expect(find.byType(TextFormField), findsNWidgets(2));
    });
  }
}
