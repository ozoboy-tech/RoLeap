import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roleap/features/home/presentation/home_screen.dart';
import 'package:roleap/features/opportunities/domain/feed.dart';
import 'package:roleap/features/opportunities/domain/offer.dart';
import 'package:roleap/features/opportunities/domain/search.dart';
import 'package:roleap/features/opportunities/presentation/offer_controller.dart';
import 'package:roleap/features/profile/domain/profile.dart';
import 'package:roleap/main.dart';

import 'support/fake_auth.dart';
import 'support/preview.dart';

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

class _SearchOffers extends _Offers implements SearchRepository {
  final saved = <String, SearchJson>{};
  final commands = <SearchJson>[];
  int enabled = 1, healthy = 1;
  OfferFailure? searchFailure;
  Completer<void>? delayed;

  @override
  Future<SearchLibrary> searches(String account, {SearchJson? change}) async {
    await delayed?.future;
    if (searchFailure != null) throw searchFailure!;
    if (change != null) {
      commands.add(change);
      final id = change['id'] as String;
      if (change['delete'] == true) {
        saved.remove(id);
      } else {
        final other = saved[change['pause_id']];
        if (other != null) {
          other['slot'] = null;
          other['version']++;
        }
        saved[id] = {
          ...change,
          'version': change['version'] + 1,
          'slot': change['active'] != true
              ? null
              : saved[id]?['slot'] ??
                    [1, 2, 3, 4, 5].firstWhere(
                      (n) => !saved.values.any((s) => s['slot'] == n),
                    ),
        };
      }
    }
    return SearchLibrary.fromJson({
      'health': {'enabled': enabled, 'healthy': healthy},
      'searches': saved.values.toList(),
    });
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

  test('Le montant, la période et la devise doivent être comparables', () {
    Offer paid({
      int? low,
      int? high,
      String currency = 'XOF',
      PayPeriod unit = PayPeriod.month,
    }) => Offer(
      key: (id: '1', personal: false),
      title: 'Mission',
      created: today,
      pay: Pay.paid,
      currency: currency,
      payPeriod: unit,
      amountMin: low,
      amountMax: high,
    );
    final f = Feed(amount: 120000, currency: 'XOF', period: PayPeriod.month);
    expect(f.match(paid(low: 120000)), Match.yes);
    expect(f.match(paid(high: 119999)), Match.no);
    expect(f.match(paid(low: 100000, high: 130000)), Match.uncertain);
    expect(f.match(paid(high: 100, currency: 'EUR')), Match.uncertain);
    expect(f.match(paid(low: 130000, unit: PayPeriod.year)), Match.uncertain);
    expect(f.match(sample('Sans solde', pay: Pay.unpaid)), Match.no);
  });
  test('Les critères enregistrés suivent le jour et le profil courant', () {
    final c = Criteria()
      ..query = '  economiste  '
      ..occupation = 'Études'
      ..mode = Mode.hybrid
      ..category = Goal.employment
      ..days = 7
      ..experience = 2
      ..place = 'Segou'
      ..order = Order.recent;
    final copy = c.copy();
    c.remove('place');
    expect(copy.place, 'Segou');
    expect(copy.query, 'economiste');
    expect(copy.order, Order.recent);
    final offer = Offer(
      key: (id: '1', personal: false),
      title: 'Économiste',
      occupation: 'Chargé d’études',
      mode: Mode.hybrid,
      location: 'Ségou',
      created: today,
      published: today.subtract(const Duration(days: 6)),
      experienceMin: 2,
      category: Goal.employment,
    );
    expect(copy.feed(choices, today).match(offer), Match.yes);
    expect(
      copy.feed(choices, today.add(const Duration(days: 1))).match(offer),
      Match.no,
    );
    final other = Profile(goals: [Goal.internship], mobility: Mobility.remote);
    expect(copy.feed(other, today).match(offer), Match.no);
    copy.personalized = false;
    expect(copy.feed(other, today).match(offer), Match.yes);
    copy.experience = 1;
    expect(copy.feed(choices, today).match(offer), Match.no);
    expect(Feed(experience: 0).match(sample('Stage')), Match.uncertain);
    expect(Feed(publishedSince: today).match(sample('Stage')), Match.uncertain);
    expect(Feed(mode: Mode.onsite).match(offer), Match.no);
  });
  for (final denyOffers in [true, false]) {
    test(
      'La révocation de ${denyOffers ? "la liste" : "la recherche"} invalide la seconde lecture',
      () async {
        final source = _SearchOffers()..add(sample('A'));
        final model = OfferController(source, 'A');
        addTearDown(model.dispose);
        await model.reload();
        model.remember(Criteria()..query = 'Mission');
        final wait = Completer<void>();
        if (denyOffers) {
          source.failure = OfferFailure.session;
          source.delayed = wait;
        } else {
          source.searchFailure = OfferFailure.session;
          source.pending = wait;
        }
        final request = model.reload();
        await Future<void>.delayed(Duration.zero);
        expect(model.revoked, isTrue);
        wait.complete();
        await request;
        expect(model.library, isNull);
        expect(model.recent, isEmpty);
        expect(model.loaded, isFalse);
        expect(model.offers, isEmpty);
        expect(await model.updateSearches(), isFalse);
        await expectLater(model.save({}), throwsA(OfferFailure.session));
      },
    );
  }

  Future<void> launch(WidgetTester t, {bool compact = false}) async {
    await previewFonts(t);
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
      RepaintBoundary(
        key: const ValueKey("preview"),
        child: RoLeapApp(
          service: auth,
          profiles: _Profiles(),
          offers: repo,
          links: auth.links.stream,
        ),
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

  for (final compact in [false, true]) {
    testWidgets(
      'Filtres, retrait ciblé et recherches récentes, compact $compact',
      (t) async {
        final source = _SearchOffers()
          ..add(sample('Stage en finance', location: 'Ségou'));
        repo = source;
        await launch(t, compact: compact);
        await feed(t);
        await snap(t, 'fil-$compact');
        await tap(t, 'Filtres');
        await snap(t, 'filtres-$compact');
        await t.enterText(find.byType(TextFormField).first, 'finance');
        await t.enterText(find.byType(TextFormField).at(2), 'Bamako');
        await tap(t, 'Afficher les résultats');
        expect(find.text('Stage en finance'), findsNothing);
        await tap(t, 'Retirer le lieu et relancer');
        expect(find.text('Stage en finance'), findsOneWidget);
        expect(find.text('finance'), findsOneWidget);
        await tap(t, 'Suggestions et recherches récentes');
        expect(find.text('Suggestions'), findsOneWidget);
        await tap(t, 'Effacer');
        expect(find.text('Recherches récentes'), findsNothing);
        await tap(t, 'Stage en finance');
        expect(find.text('Stage en finance'), findsWidgets);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'Enregistrer, suspendre, modifier et supprimer, compact $compact',
      (t) async {
        final source = _SearchOffers()
          ..enabled = 0
          ..healthy = 0;
        repo = source;
        await launch(t, compact: compact);
        await feed(t);
        expect(find.text('Aucune source activée'), findsOneWidget);
        await snap(t, 'sources-$compact');
        await t.enterText(find.byType(TextField).first, 'Analyse');
        await tap(t, 'Enregistrer la recherche');
        await t.enterText(find.byType(TextFormField).first, 'Mes stages');
        await tap(t, 'Alerte de nouvelles offres');
        await tap(t, 'Tous les jours');
        await snap(t, 'sauver-$compact');
        await tap(t, 'Enregistrer la recherche');
        expect(source.commands.single['frequency'], 'daily');
        expect(source.commands.single['filters']['query'], 'Analyse');
        await tap(t, 'Mes recherches');
        await snap(t, 'enregistrees-$compact');
        await tap(t, 'Gérer Mes stages');
        await tap(t, 'Mettre en pause');
        expect(source.saved.values.single['slot'], isNull);
        await tap(t, 'Gérer Mes stages');
        await tap(t, 'Modifier la recherche');
        await t.enterText(find.byType(TextFormField).first, 'Études');
        await tap(t, 'Enregistrer les modifications');
        expect(source.saved.values.single['slot'], isNull);
        expect(source.saved.values.single['frequency'], 'daily');
        await tap(t, 'Gérer Études');
        await tap(t, 'Activer');
        expect(find.text('1 sur 5'), findsOneWidget);
        await tap(t, 'Gérer Études');
        await tap(t, 'Supprimer');
        await tap(t, 'Annuler');
        expect(source.saved.length, 1);
        await tap(t, 'Gérer Études');
        await tap(t, 'Supprimer');
        await tap(t, 'Supprimer la recherche');
        expect(source.commands.last['confirmed'], true);
        expect(source.saved, isEmpty);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('Le remplacement à cinq demande une cible et une confirmation', (
    t,
  ) async {
    final source = _SearchOffers();
    repo = source;
    for (int i = 1; i <= 6; i++) {
      source.saved['$i'] = {
        'name': 'Fil $i',
        'id': '$i',
        'version': 2,
        'slot': i > 5 ? null : i,
        'frequency': 'weekly',
        'filters': (Criteria()..query = 'Poste $i').toJson(),
      };
    }
    await launch(t);
    await feed(t);
    await tap(t, 'Mes recherches');
    await tap(t, 'Gérer Fil 6');
    await tap(t, 'Activer');
    await tap(t, 'Annuler');
    expect(source.commands, isEmpty);
    await tap(t, 'Gérer Fil 6');
    await tap(t, 'Activer');
    await tap(t, 'À mettre en pause');
    await tap(t, 'Fil 2');
    await snap(t, 'remplacer');
    await tap(t, 'Confirmer le changement');
    expect(source.commands.single['pause_id'], '2');
    expect(source.commands.single['pause_version'], 2);
    expect(source.commands.single['confirmed'], true);
    expect(source.saved['2']!['slot'], isNull);
    expect(source.saved['6']!['slot'], 2);
    await tap(t, 'Fil 6');
    expect(find.text('Poste 6'), findsOneWidget);
  });
  testWidgets('Ne pas transformer une panne de collecte en recherche vide', (
    t,
  ) async {
    final source = _SearchOffers()..enabled = 2;
    repo = source;
    await launch(t);
    await feed(t);
    expect(find.text('Résultats partiels'), findsOneWidget);
    source.healthy = 0;
    await tap(t, 'Actualiser');
    expect(find.text('Sources indisponibles'), findsOneWidget);
    source.searchFailure = OfferFailure.unavailable;
    await tap(t, 'Réessayer');
    expect(find.text('État des sources inconnu'), findsOneWidget);
    source.searchFailure = null;
    source.healthy = 2;
    await tap(t, 'Réessayer');
    expect(find.text('État des sources inconnu'), findsNothing);
  });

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
