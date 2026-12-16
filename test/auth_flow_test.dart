import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roleap/features/auth/domain/auth_service.dart';
import 'package:roleap/features/auth/presentation/auth_controller.dart';
import 'package:roleap/main.dart';

import 'support/fake_auth.dart';

void main() {
  late FakeAuth service;
  late AuthController access;

  Future<void> start() async {
    access = AuthController(service, service.links.stream);
    addTearDown(access.dispose);
    await Future<void>.delayed(Duration.zero);
  }

  setUp(() => service = FakeAuth());

  test('Un double appui ne déclenche qu’une inscription', () async {
    await start();
    service.waiting = Completer();
    final first = access.submit(
      'test@example.com',
      'fictif-test',
      register: true,
    );
    expect(
      await access.submit('test@example.com', 'fictif-test', register: true),
      isNull,
    );
    service.waiting!.complete();
    expect(await first, FormResult.checkRegistration);
    expect(service.registrations, 1);
    expect(access.account, isNull);
  });

  test(
    'Rejet des destinations incorrectes, codes doublés et jetons implicites',
    () async {
      await start();
      for (final uri in [
        'https://auth/callback?code=1111111111111111',
        'io.roleap.mobile://auth.invalid/callback?code=1111111111111111',
        'io.roleap.mobile://auth:22/callback?code=1111111111111111',
        'io.roleap.mobile://auth/other?code=1111111111111111',
        '$authCallback?code=1111111111111111&code=2222222222222222',
        '$authCallback?code=1111111111111111&type=recovery',
        '$authCallback#access_token=interdit',
        '$authCallback?code=1111111111111111#access_token=interdit',
        '$authCallback?code=',
        '$authCallback?%FF=invalid',
        '$authCallback?code=${'a' * 4100}',
        '$authCallback?code=%FF',
      ]) {
        await access.receive(Uri.parse(uri));
      }
      expect(service.exchanges, 0);
      expect(access.error, AccessError.invalidLink);
      expect(access.page, AccessPage.public);
      await access.changePassword('fictif-test');
      expect(service.changes, 0);
    },
  );

  test('Un lien illisible n’empêche pas le retour valide suivant', () async {
    await start();
    service.links.add(Uri.parse('$authCallback?code=%FF'));
    await Future<void>.delayed(Duration.zero);
    expect(access.error, AccessError.invalidLink);
    expect(service.exchanges, 0);
    service.links.add(FakeAuth.callback);
    await Future<void>.delayed(Duration.zero);
    expect(service.exchanges, 1);
    expect(access.page, AccessPage.connected);
  });

  test('Un lien ne peut pas changer le compte actif', () async {
    service.restored = FakeAuth.user;
    await start();
    await access.receive(FakeAuth.callback);
    expect(service.exchanges, 0);
    expect(access.page, AccessPage.connected);
    service.events.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(access.account, isNull);
    expect(access.page, AccessPage.public);
  });

  test('Restauration impossible hors ligne puis nouvel essai', () async {
    service.failure = AccessError.network;
    await start();
    expect(access.page, AccessPage.unavailable);
    expect(access.account, isNull);
    service.failure = null;
    service.restored = FakeAuth.user;
    await access.restore();
    expect(access.page, AccessPage.connected);
    service.failure = AccessError.offlineLogout;
    await access.logout();
    expect(access.account, isNull);
    expect(access.page, AccessPage.public);
    expect(access.error, AccessError.offlineLogout);
  });

  test(
    'Après annulation de la récupération, aucune modification possible',
    () async {
      service.recovery = true;
      await start();
      await access.receive(FakeAuth.callback);
      expect(access.page, AccessPage.recovery);
      await access.logout();
      await access.changePassword('fictif-test');
      expect(service.changes, 0);
      expect(access.page, AccessPage.public);
    },
  );

  test('Une adresse non confirmée ouvre la proposition de renvoi', () async {
    await start();
    service.failure = AccessError.unconfirmed;
    final result = await access.submit(
      'test@example.com',
      'fictif-test',
      register: false,
    );
    expect(result, FormResult.unconfirmed);
    expect(access.account, isNull);
    service.failure = null;
    await access.sendLink('test@example.com', registration: true);
    expect(service.sent, 1);
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('Inscription sur petit écran, confirmation puis déconnexion', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      RoLeapApp(service: service, links: service.links.stream),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('Créer mon compte'));
    await tester.enterText(
      find.byType(TextFormField).first,
      'test@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'court');
    await tap(tester, find.text('Créer mon compte'));
    expect(find.text('Utilisez au moins 8 caractères.'), findsOneWidget);
    expect(service.registrations, 0);
    await tester.enterText(find.byType(TextFormField).last, 'essai-fictif');
    await tap(tester, find.text('Créer mon compte'));
    expect(find.text('Confirmez votre e-mail'), findsOneWidget);
    service.links.add(FakeAuth.callback);
    await tester.pumpAndSettle();
    expect(find.text('Vous êtes connecté'), findsOneWidget);
    expect(find.text('test@example.com'), findsOneWidget);
    await tap(tester, find.text('Se déconnecter'));
    expect(find.text('Créer mon compte'), findsOneWidget);
    expect(find.text('test@example.com'), findsNothing);
    expect(service.logouts, 1);
  });

  testWidgets('Erreur de connexion puis accès avec le bon compte', (
    tester,
  ) async {
    await tester.pumpWidget(RoLeapApp(service: service));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Se connecter'));
    await tester.enterText(
      find.byType(TextFormField).first,
      'test@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'fictif');
    service.failure = AccessError.credentials;
    await tap(tester, find.text('Se connecter').last);
    expect(find.text(AccessError.credentials.message), findsOneWidget);
    service.failure = null;
    await tap(tester, find.text('Se connecter').last);
    expect(find.text('Se déconnecter'), findsOneWidget);
  });

  testWidgets('Apple désactivé conserve Google et l’e-mail accessibles', (
    tester,
  ) async {
    service.appleEnabled = false;
    await tester.pumpWidget(RoLeapApp(service: service));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Se connecter'));
    final apple = find.widgetWithText(OutlinedButton, 'Apple indisponible');
    expect(tester.widget<OutlinedButton>(apple).onPressed, isNull);
    expect(find.text('Continuer avec Google'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('Une configuration absente bloque toute connexion', (
    tester,
  ) async {
    await tester.pumpWidget(const RoLeapApp(service: null));
    expect(find.text('Configuration indisponible'), findsOneWidget);
    expect(find.text('Créer mon compte'), findsNothing);
  });
}
