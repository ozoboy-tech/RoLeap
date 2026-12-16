import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roleap/features/auth/domain/auth_service.dart';
import 'package:roleap/features/home/presentation/home_screen.dart';
import 'package:roleap/features/profile/domain/profile.dart';
import 'package:roleap/features/profile/data/supabase_profile_repository.dart';
import 'package:roleap/features/profile/presentation/profile_controller.dart';
import 'package:roleap/main.dart';

import 'support/fake_auth.dart';

/// Double en mémoire réservé à la recette, sans accès à Supabase.
class _Repository implements ProfileRepository {
  final profiles = <String, Profile>{};
  ProfileFailure? failure;
  int writes = 0, reads = 0;
  Completer<void>? pending;
  @override
  Future<Profile?> load(String accountId) async {
    reads++;
    if (failure != null) throw failure!;
    return profiles[accountId];
  }

  @override
  Future<Profile> save(String accountId, Profile draft) async {
    writes++;
    await pending?.future;
    if (failure != null) throw failure!;
    return profiles[accountId] = draft.change(version: draft.version + 1);
  }
}

void main() {
  late _Repository repo;
  late FakeAuth auth;
  setUp(() {
    repo = _Repository();
    auth = FakeAuth()..restored = FakeAuth.user;
  });

  Profile saved() => repo.profiles[FakeAuth.user.id]!;
  void existing() {
    repo.profiles[FakeAuth.user.id] = Profile(
      goals: [Goal.employment, Goal.freelance],
      mobility: Mobility.places,
      places: ['Bamako'],
      includeRemote: true,
      version: 1,
    );
  }

  Future<void> launch(
    WidgetTester t, {
    double width = 411,
    double scale = 1,
    bool dark = false,
  }) async {
    t.view.physicalSize = Size(width, 820);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.platformBrightnessTestValue = dark
        ? Brightness.dark
        : Brightness.light;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpWidget(
      RoLeapApp(service: auth, profiles: repo, links: auth.links.stream),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    // Attendre la nouvelle hauteur de la fenêtre après ouverture du clavier.
    await t.pumpAndSettle();
    final f = find.text(label).evaluate().isEmpty
        ? find.byTooltip(label)
        : find.text(label).last;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  test(
    'Le contrat conserve les neuf catégories, les champs et la priorité',
    () {
      final input = Profile(
        goals: Goal.values.reversed.toList(),
        mobility: Mobility.places,
        places: ['Ville A', 'Pays B'],
        urgency: Urgency.flexible,
        version: 3,
        details: {for (final d in Detail.values) d: d.name},
      );
      final json = SupabaseProfileRepository.encode(input);
      final result = SupabaseProfileRepository.decode('A', {
        'owner_id': 'A',
        'profile': json,
      });
      expect(SupabaseProfileRepository.encode(result!), equals(json));
      expect(
        () => SupabaseProfileRepository.decode('B', {
          'owner_id': 'A',
          'profile': json,
        }),
        throwsA(ProfileFailure.session),
      );
      expect(
        () => SupabaseProfileRepository.decode('A', {'owner_id': 'A'}),
        throwsA(ProfileFailure.unavailable),
      );
      expect(() => input.change(places: []), throwsFormatException);
      expect(
        () => input.change(places: ['Lieu', 'lieu']),
        throwsFormatException,
      );
      expect(
        () => input.change(
          priorities: (goals: [Goal.training, Goal.training], urgency: null),
        ),
        throwsFormatException,
      );
      expect(
        () =>
            Profile(goals: [], mobility: Mobility.remote, includeRemote: true),
        throwsFormatException,
      );
    },
  );

  test('Double enregistrement et résultat après déconnexion ignorés', () async {
    existing();
    final model = ProfileController(repo, FakeAuth.user.id);
    repo.pending = Completer<void>();
    final work = model.save(saved());
    expect(await model.save(saved()), isFalse);
    model.dispose();
    repo.pending!.complete();
    expect(await work, isFalse);
    expect(repo.writes, 1);
    expect(model.confirmed, isNull);
  });

  testWidgets(
    'Exploration, choix obligatoire, télétravail, aide et accueil sans CV',
    (t) async {
      await launch(t);
      await tap(t, 'Continuer');
      expect(
        find.textContaining('Choisissez une catégorie ou'),
        findsOneWidget,
      );
      await tap(t, 'Je préfère explorer');
      expect(find.text('Exploration libre'), findsOneWidget);
      await tap(t, 'Enregistrer mes choix');
      expect(repo.writes, 0);
      await tap(t, 'Toutes les destinations');
      await tap(t, 'Inclure aussi le télétravail');
      await tap(t, 'Enregistrer mes choix');
      expect(saved().exploring, isTrue);
      expect(saved().includeRemote, isTrue);
      expect(saved().urgency, isNull);
      expect(saved().details, isEmpty);
      await tap(t, 'Enregistrer ou suivre ?');
      expect(find.textContaining('WhatsApp'), findsOneWidget);
      await tap(t, 'Revenir aux choix');
      expect(repo.writes, 1);
      await tap(t, 'Accéder à l’accueil');
      expect(find.text('Toutes les catégories'), findsOneWidget);
      await tap(t, 'Masquer');
      expect(saved().showHelp, isFalse);
      expect(find.text('Pour bien démarrer'), findsNothing);
      await tap(t, 'Mon profil');
      await tap(t, 'Aide au démarrage');
      expect(saved().showHelp, isTrue);
      await tap(t, 'Se déconnecter');
      expect(find.text('Créer mon compte'), findsOneWidget);
      expect(find.text('Toutes les catégories'), findsNothing);
    },
  );

  testWidgets('Une seule catégorie, deux lieux et reprise après coupure', (
    t,
  ) async {
    await launch(t);
    await tap(t, 'Stage');
    await tap(t, 'Continuer');
    expect(find.text('Votre objectif principal'), findsNothing);
    await tap(t, 'Villes ou pays de mon choix');
    await tap(t, 'Enregistrer mes choix');
    expect(find.text('Indiquez une ville ou un pays.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Bamako, Mali');
    await tap(t, 'Ajouter ce lieu');
    await t.enterText(find.byType(TextField), 'Dakar');
    repo.failure = ProfileFailure.unavailable;
    await tap(t, 'Enregistrer mes choix');
    expect(find.textContaining('Enregistrement non confirmé'), findsOneWidget);
    expect(find.text('Par où commencer ?'), findsNothing);
    await tap(t, 'Revenir à mes choix');
    repo.failure = null;
    await tap(t, 'Enregistrer mes choix');
    expect(saved().places, ['Bamako, Mali', 'Dakar']);
    expect(saved().goals, [Goal.internship]);
    expect(saved().details.containsKey(Detail.residence), isFalse);
    await tap(t, 'Trouver une opportunité');
    expect(find.text('Modifier mon profil'), findsOneWidget);
  });

  testWidgets('Plusieurs objectifs, retour, priorité et distance uniquement', (
    t,
  ) async {
    await launch(t, dark: true);
    await tap(t, 'Emploi');
    await tap(t, 'Freelance');
    await tap(t, 'Continuer');
    await tap(t, 'Modifier ma sélection');
    await tap(t, 'Continuer');
    await tap(t, 'Freelance');
    await tap(t, 'Confirmer ma priorité');
    await tap(t, 'À distance uniquement');
    expect(find.text('Inclure aussi le télétravail'), findsNothing);
    await tap(t, 'Enregistrer mes choix');
    expect(saved().goals, [Goal.freelance, Goal.employment]);
    expect(saved().mobility, Mobility.remote);
  });

  testWidgets(
    'Révision annulée, puis priorité, urgence et parcours enregistrés',
    (t) async {
      existing();
      await launch(t);
      expect(find.text('Emploi et freelance'), findsOneWidget);
      await tap(t, 'Mon profil');
      await tap(t, 'Mes objectifs');
      await tap(t, 'Freelance');
      await tap(t, 'Annuler');
      expect(repo.writes, 0);
      await tap(t, 'Mes objectifs');
      await tap(t, 'Freelance');
      await tap(t, 'Dès que possible');
      await tap(t, 'Enregistrer les modifications');
      expect(saved().urgency, Urgency.soon);
      expect(saved().goals.first, Goal.freelance);
      await tap(t, 'test@example.com');
      await t.enterText(find.byType(TextFormField).first, 'Awa');
      await tap(t, 'Enregistrer les modifications');
      for (final field in [
        Detail.experience,
        Detail.skills,
        Detail.education,
      ]) {
        await tap(t, field.label);
        await t.enterText(find.byType(TextFormField), 'Saisie ${field.name}');
        await tap(t, 'Enregistrer les modifications');
        expect(saved().details[field], 'Saisie ${field.name}');
      }
      await tap(t, 'Zone et mobilité');
      await tap(t, 'À distance uniquement');
      await tap(t, 'Enregistrer mes choix');
      expect(saved().places, isEmpty);
      expect(saved().includeRemote, isFalse);
      await tap(t, 'Retour');
      expect(find.text('Bonjour Awa'), findsOneWidget);
      expect(find.text('Freelance et emploi'), findsOneWidget);
      expect(saved().urgency, Urgency.soon);
    },
  );

  testWidgets('La lecture en erreur ne crée pas un nouveau profil', (t) async {
    existing();
    repo.failure = ProfileFailure.setup;
    await launch(t);
    expect(find.text('Que cherchez-vous ?'), findsNothing);
    expect(find.text('Se déconnecter'), findsOneWidget);
    repo.failure = null;
    await tap(t, 'Réessayer');
    expect(find.text('Bienvenue !'), findsOneWidget);
    repo.failure = ProfileFailure.conflict;
    await tap(t, 'Masquer');
    repo.failure = null;
    await tap(t, 'Recharger le profil');
    expect(find.text('Pour bien démarrer'), findsOneWidget);
    expect(repo.writes, 1);
  });

  testWidgets('Retour PKCE de récupération sans lecture du profil', (t) async {
    auth.restored = null;
    auth.recovery = true;
    await launch(t);
    auth.links.add(FakeAuth.callback);
    await t.pumpAndSettle();
    expect(repo.reads, 0);
    expect(find.text('Que cherchez-vous ?'), findsNothing);
  });

  testWidgets(
    'Confirmation, profil puis changement de compte sur le même téléphone',
    (t) async {
      existing();
      auth.restored = null;
      await launch(t);
      auth.links.add(FakeAuth.callback);
      await t.pumpAndSettle();
      expect(find.text('Emploi et freelance'), findsOneWidget);
      await tap(t, 'Mon profil');
      await tap(t, 'Se déconnecter');
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      auth = FakeAuth()
        ..restored = const Account('autre@example.com', [
          'google',
        ], id: 'test-b');
      await launch(t);
      expect(find.text('Emploi et freelance'), findsNothing);
      expect(find.text('Que cherchez-vous ?'), findsOneWidget);
      expect(find.text('autre@example.com'), findsOneWidget);
      await tap(t, 'Se déconnecter');
      expect(find.text('Créer mon compte'), findsOneWidget);
    },
  );

  testWidgets('Retour Android ferme la sélection sans perdre le brouillon', (
    t,
  ) async {
    existing();
    await launch(t);
    await tap(t, 'Mon profil');
    await tap(t, 'Mes objectifs');
    await tap(t, 'Sans urgence');
    await tap(t, 'Gérer la liste');
    await tap(t, 'Stage');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, 'Enregistrer les modifications');
    expect(saved().urgency, Urgency.flexible);
    expect(saved().goals, [Goal.employment, Goal.freelance]);
  });

  testWidgets(
    'Les données disparaissent quand la session expire, même sous un panneau',
    (t) async {
      existing();
      await launch(t);
      await tap(t, 'Notifications');
      auth.events.add(null);
      await t.pumpAndSettle();
      expect(find.text('Créer mon compte'), findsOneWidget);
      expect(find.text('Notifications'), findsNothing);
      expect(find.text('Emploi et freelance'), findsNothing);
    },
  );

  testWidgets(
    'Écran étroit en sombre avec texte agrandi, clavier et navigation',
    (t) async {
      await launch(t, width: 320, scale: 1.8, dark: true);
      await tap(t, 'Je préfère explorer');
      await tap(t, 'Villes ou pays de mon choix');
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(t.view.resetViewInsets);
      await t.enterText(find.byType(TextField), 'Ville A');
      await tap(t, 'Enregistrer mes choix');
      t.view.resetViewInsets();
      await tap(t, 'Accéder à l’accueil');
      for (final item in [...Destination.values.skip(1), Destination.home]) {
        await t.tap(find.byKey(ValueKey(item)));
        await t.pumpAndSettle();
        expect(find.text(item.label), findsWidgets);
      }
      await tap(t, 'Mon profil');
      await tap(t, 'Mes objectifs');
      await tap(t, 'Gérer la liste');
      await tap(t, 'Emploi');
      await tap(t, 'Continuer');
      await tap(t, 'Enregistrer les modifications');
      expect(saved().goals, [Goal.employment]);
    },
  );
}
