import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roleap/features/home/presentation/home_screen.dart';
import 'package:roleap/features/opportunities/domain/feed.dart';
import 'package:roleap/features/opportunities/domain/offer.dart';
import 'package:roleap/features/opportunities/presentation/offer_controller.dart';
import 'package:roleap/features/profile/domain/profile.dart';
import 'package:roleap/main.dart';

import 'support/fake_auth.dart';

final today = DateTime.utc(2026, 12, 16);
final choices = Profile(
  goals: [Goal.internship, Goal.employment],
  mobility: Mobility.places,
  places: ['Ségou'],
  includeRemote: true,
  version: 1,
);

Offer sample(
  String id, {
  String? location,
  Mode? mode,
  Pay pay = Pay.unknown,
  Goal category = Goal.internship,
  DateTime? deadline,
  DateTime? instant,
  bool personal = false,
}) => Offer(
  key: (id: id, personal: personal),
  title: id,
  created: today,
  category: category,
  organization: 'Association',
  location: location,
  mode: mode,
  pay: pay,
  deadline: deadline,
  instant: instant,
  sources: [
    Publication(
      'Source A',
      'https://example.org/a',
      official: true,
      available: true,
      deadline: today,
    ),
    Publication(
      'Source B',
      'https://example.org/b',
      official: false,
      available: false,
      deadline: today.add(const Duration(days: 1)),
    ),
  ],
  requirements: const [
    Requirement(
      'document',
      'Diplôme',
      'uncertain',
      'Une copie peut être demandée.',
    ),
  ],
);

class _Profiles implements ProfileRepository {
  @override
  Future<Profile?> load(String accountId) async => choices;
  @override
  Future<Profile> save(String accountId, Profile draft) async =>
      throw UnsupportedError('Profil en lecture seule');
}

class _Offers implements OfferRepository {
  final rows = <OfferKey, SavedOffer>{};
  int writes = 0, marks = 0;
  Completer<void>? pending;
  OfferFailure? failure;
  void add(Offer item, {bool saved = false}) =>
      rows[item.key] = (offer: item, added: saved ? today : null);
  @override
  Future<Library> load(String account) async {
    await pending?.future;
    if (failure != null) throw failure!;
    return (serverTime: today, items: rows.values.toList());
  }

  @override
  Future<Bookmark> mark(
    String account,
    OfferKey key,
    bool wanted, {
    bool acceptLoss = false,
  }) async {
    marks++;
    final item = rows[key]!.offer;
    final removed = item.ended(today) && !wanted;
    if (removed && !acceptLoss) throw OfferFailure.conflict;
    if (removed) {
      rows.remove(key);
    } else {
      add(item, saved: wanted);
    }
    return (added: wanted ? today : null, removed: removed);
  }

  @override
  Future<SavedOffer> save(String account, Map<String, dynamic> draft) async {
    writes++;
    if (failure != null) throw failure!;
    final id = (draft['id'] ?? 'private') as String;
    final key = (id: id, personal: true);
    final item = Offer(
      key: key,
      title: draft['title'],
      created: today,
      source: draft['source_note'],
      reference: draft['url_text'],
      category: draft['category_code'] == null
          ? null
          : Goal.values.byName(draft['category_code']),
      description: draft['description'],
      version: (draft['version'] as int) + 1,
    );
    return rows[key] = (offer: item, added: rows[key]?.added);
  }
}

void main() {
  late _Offers repo;
  setUp(() => repo = _Offers());

  test('Objectifs, classement, exploration et lieux avec ou sans accent', () {
    final feed = Feed(profile: choices);
    final a = sample('Économiste', location: 'Segou, Mali');
    final b = sample('Conseil', category: Goal.employment, mode: Mode.remote);
    expect(feed.match(a), Match.yes);
    expect(feed.match(b), Match.yes);
    expect(feed.compare(a, b, Order.relevance), isNegative);
    expect(
      feed.match(sample('Distant', location: 'Autre', mode: Mode.onsite)),
      Match.no,
    );
    expect(feed.match(sample('Inconnu')), Match.uncertain);
    expect(feed.match(sample('Privé', personal: true)), Match.no);
    expect(feed.match(sample('Mission', category: Goal.freelance)), Match.no);
    expect(Feed(query: 'economiste').match(a), Match.yes);
    expect(
      Feed(
        profile: Profile(goals: [], mobility: Mobility.remote),
      ).match(b),
      Match.yes,
    );
    expect(choices.goals.first, Goal.internship);
  });
  test('Une rémunération inconnue est distincte d’un refus explicite', () {
    final f = Feed(paid: true);
    expect(f.match(sample('A')), Match.uncertain);
    expect(f.match(sample('B', pay: Pay.unpaid)), Match.no);
    expect(f.match(sample('C', pay: Pay.paid)), Match.yes);
  });
  test('Échéance au jour inclus, à la seconde, ou absente', () {
    final offer = sample('A', deadline: today);
    expect(offer.ended(today.add(const Duration(hours: 23))), isFalse);
    expect(offer.ended(today.add(const Duration(days: 1))), isTrue);
    expect(sample('B', instant: today).ended(today), isTrue);
    expect(sample('C').ended(DateTime.utc(2200)), isFalse);
    expect(offer.conflictingDates, isTrue);
  });
  test('Ouverture réservée à une source HTTPS accessible', () {
    for (final link in [
      'javascript:void(0)',
      'file:///a',
      'http://example.org',
      'https://u@example.org',
      'https://example.org:8080',
    ]) {
      expect(
        Publication('A', link, official: true, available: true).address,
        isNull,
      );
    }
    expect(sample('A').sources.last.address, isNull);
    expect(sample('A').sources.first.address?.host, 'example.org');
  });
  test('Réponse tardive ignorée après destruction de la session', () async {
    final model = OfferController(repo, 'A');
    repo
      ..add(sample('A'))
      ..pending = Completer<void>();
    final request = model.reload();
    model.dispose();
    repo.pending!.complete();
    await request;
    expect(model.offers, isEmpty);
  });
  test('Plus aucun résultat après révocation', () async {
    final model = OfferController(repo, 'A');
    addTearDown(model.dispose);
    repo.add(sample('A'));
    await model.reload();
    expect(model.catalog, isNotEmpty);
    repo.failure = OfferFailure.session;
    await model.reload();
    expect(model.offers, isEmpty);
    expect(model.failure, OfferFailure.session);
  });

  Future<void> launch(WidgetTester t, {bool compact = false}) async {
    t.view.physicalSize = Size(compact ? 320 : 411, 850);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.platformBrightnessTestValue = compact
        ? Brightness.dark
        : Brightness.light;
    t.platformDispatcher.textScaleFactorTestValue = compact ? 1.8 : 1;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final auth = FakeAuth()..restored = FakeAuth.user;
    await t.pumpWidget(
      RoLeapApp(
        service: auth,
        profiles: _Profiles(),
        offers: repo,
        links: auth.links.stream,
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String name) async {
    await t.pumpAndSettle();
    final text = find.text(name);
    final f = text.evaluate().isNotEmpty
        ? text.last
        : find.byTooltip(name).last;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> feed(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey(Destination.offers)));
    await t.pumpAndSettle();
  }

  Future<void> enter(WidgetTester t, String key, String text) async {
    final f = find.byKey(ValueKey(key));
    await t.ensureVisible(f);
    await t.enterText(f, text);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Accueil, création sans lien, modification et retrait sans perdre la fiche',
    (t) async {
      await launch(t);
      await tap(t, 'Ajouter');
      await tap(t, 'Enregistrer une offre');
      await tap(t, 'Enregistrer pour moi');
      expect(repo.writes, 0);
      await enter(t, 'title', 'Stage privé');
      await enter(t, 'source_note', 'Message');
      await tap(t, 'Catégorie');
      await tap(t, 'Stage');
      await tap(t, 'Enregistrer pour moi');
      expect(find.text('Mon annonce'), findsOneWidget);
      expect(repo.rows.values.single.offer.reference, isNull);
      expect(repo.rows.values.single.offer.category, Goal.internship);
      await tap(t, 'Ajouter aux favoris');
      expect(repo.marks, 1);
      await tap(t, 'Modifier mon annonce');
      await enter(t, 'title', 'Stage modifié');
      await tap(t, 'Enregistrer les modifications');
      expect(repo.rows.values.single.offer.version, 2);
      expect(repo.rows.values.single.added, isNotNull);
      await tap(t, 'Retour');
      await tap(t, 'Mes favoris');
      expect(find.text('Stage modifié'), findsOneWidget);
      await tap(t, 'Retirer des favoris');
      await tap(t, 'Retirer des favoris');
      expect(find.text('Aucun favori pour le moment'), findsOneWidget);
      await tap(t, 'Retour');
      await tap(t, 'Mes ajouts');
      expect(find.text('Stage modifié'), findsOneWidget);
      expect(repo.rows.length, 1);
    },
  );
  testWidgets(
    'Fil, critères incertains, fiche, sources et pièces sans écriture',
    (t) async {
      repo
        ..add(sample('Analyse', location: 'Ségou'))
        ..add(sample('À préciser'))
        ..add(sample('Autre', category: Goal.training));
      await launch(t);
      await feed(t);
      expect(find.text('Analyse'), findsOneWidget);
      expect(find.text('Autre'), findsNothing);
      await tap(t, 'À vérifier (1)');
      expect(find.text('À préciser'), findsOneWidget);
      await tap(t, 'Confirmées (1)');
      await tap(t, 'Analyse');
      await tap(t, 'Pièces à fournir');
      expect(find.text('Diplôme'), findsOneWidget);
      await tap(t, 'Fermer');
      await tap(t, 'Sources et dates');
      expect(find.text('Dates différentes'), findsOneWidget);
      expect(find.text('Source indisponible'), findsOneWidget);
      await tap(t, 'Retour');
      await tap(t, 'Retour');
      await tap(t, 'Explorer');
      await tap(t, 'Formations');
      expect(find.text('Autre'), findsOneWidget);
      await tap(t, 'Retour au fil');
      expect(find.text('Analyse'), findsOneWidget);
      expect(repo.writes + repo.marks, 0);
    },
  );
  testWidgets('Clôture et perte du dernier accès avec annulation préalable', (
    t,
  ) async {
    repo.add(sample('Ancienne', instant: today), saved: true);
    await launch(t);
    await feed(t);
    expect(find.text('Ancienne'), findsNothing);
    await tap(t, 'Mes favoris');
    await tap(t, 'Clôturées (1)');
    await tap(t, 'Retirer des favoris');
    await tap(t, 'Conserver le favori');
    expect(repo.marks, 0);
    await tap(t, 'Retirer des favoris');
    await tap(t, 'Retirer et perdre l’accès');
    expect(repo.rows, isEmpty);
  });
  testWidgets('Indisponibilité et reprise distinctes du catalogue vide', (
    t,
  ) async {
    repo.failure = OfferFailure.setup;
    await launch(t);
    await feed(t);
    expect(find.text(OfferFailure.setup.message), findsOneWidget);
    repo.failure = null;
    await tap(t, 'Réessayer');
    expect(find.text('Aucune offre publiée pour le moment'), findsOneWidget);
  });
  testWidgets(
    'Sombre, petit écran, clavier et brouillon conservé après erreur',
    (t) async {
      await launch(t, compact: true);
      await feed(t);
      await tap(t, 'Explorer');
      await tap(t, 'Bourses d’études');
      await tap(t, 'Saisir une annonce privée');
      t.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(t.view.resetViewInsets);
      await enter(t, 'title', 'Formation privée');
      t.view.resetViewInsets();
      repo.failure = OfferFailure.unavailable;
      await tap(t, 'Enregistrer pour moi');
      expect(find.text(OfferFailure.unavailable.message), findsOneWidget);
      expect(find.text('Formation privée'), findsOneWidget);
      await tap(t, 'Retour');
      await tap(t, 'Continuer la saisie');
      repo.failure = null;
      await tap(t, 'Enregistrer pour moi');
      expect(find.text('Mon annonce'), findsOneWidget);
    },
  );
}
