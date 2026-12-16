import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:roleap/main.dart';

import 'support/fake_auth.dart';

void main() {
  late FakeAuth service;
  setUp(() => service = FakeAuth());
  // Permet de retrouver un bouton même lorsqu'il se trouve
  // en dehors de la partie visible de l'écran.
  Future<void> tapText(WidgetTester tester, String label) async {
    final target = find.text(label);

    await tester.ensureVisible(target);
    await tester.pumpAndSettle();

    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  // ==========================================================
  // TEST 1 — Accéder à l'inscription
  // ==========================================================

  testWidgets('Bienvenue ouvre le formulaire d’inscription', (tester) async {
    await tester.pumpWidget(
      RoLeapApp(service: service, links: service.links.stream),
    );
    await tester.pumpAndSettle();

    await tapText(tester, 'Créer mon compte');

    expect(find.text('Créer un compte'), findsOneWidget);

    expect(find.text('Continuer avec Google'), findsOneWidget);
    expect(find.text('Continuer avec Apple'), findsOneWidget);

    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  // ==========================================================
  // TEST 2 — Empêcher une validation avec des champs vides
  // ==========================================================

  testWidgets('Les champs obligatoires sont contrôlés', (tester) async {
    await tester.pumpWidget(
      RoLeapApp(service: service, links: service.links.stream),
    );
    await tester.pumpAndSettle();

    await tapText(tester, 'Créer mon compte');

    // Deuxième appui sur le bouton du formulaire.
    await tapText(tester, 'Créer mon compte');

    expect(find.text('Saisissez votre adresse e-mail.'), findsOneWidget);

    expect(find.text('Choisissez un mot de passe.'), findsOneWidget);
  });

  // ==========================================================
  // TEST 3 — Vérifier le format de l'adresse
  // ==========================================================

  testWidgets('Une adresse incorrecte est refusée', (tester) async {
    await tester.pumpWidget(
      RoLeapApp(service: service, links: service.links.stream),
    );
    await tester.pumpAndSettle();

    await tapText(tester, 'Créer mon compte');

    await tester.enterText(
      find.byType(TextFormField).first,
      'adresse-invalide',
    );

    await tapText(tester, 'Créer mon compte');

    expect(
      find.text('Vérifiez le format de votre adresse e-mail.'),
      findsOneWidget,
    );
  });

  // ==========================================================
  // TEST 4 — Récupération et conservation de l'adresse
  // ==========================================================

  testWidgets('La récupération conserve uniquement l’adresse', (tester) async {
    await tester.pumpWidget(
      RoLeapApp(service: service, links: service.links.stream),
    );
    await tester.pumpAndSettle();

    await tapText(tester, 'Se connecter');

    await tester.enterText(
      find.byType(TextFormField).first,
      'test@example.com',
    );

    await tapText(tester, 'Mot de passe oublié ?');

    expect(find.text('Recevoir le lien'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);

    final emailField = tester.widget<TextFormField>(find.byType(TextFormField));

    expect(emailField.controller?.text, 'test@example.com');

    await tapText(tester, 'Retour à la connexion');

    expect(find.byType(TextFormField), findsNWidgets(2));
  });
}
