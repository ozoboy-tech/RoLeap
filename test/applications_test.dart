import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle, MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roleap/features/applications/data/supabase_application_repository.dart';
import 'package:roleap/features/applications/domain/application.dart';
import 'package:roleap/features/applications/presentation/application_controller.dart';
import 'package:roleap/features/applications/presentation/local_proof.dart';
import 'package:roleap/features/home/presentation/home_screen.dart';
import 'package:roleap/features/opportunities/domain/offer.dart';
import 'package:roleap/features/opportunities/presentation/offer_controller.dart';
import 'package:roleap/features/profile/domain/profile.dart';
import 'package:roleap/features/statistics/domain/statistics.dart';
import 'package:roleap/main.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show SupabaseClient, AuthClientOptions;

import 'support/fake_auth.dart';
import 'support/preview.dart';
import 'support/statistics_fixture.dart';

const stamp = '2026-12-01T11:00:00Z';
Fields step(String id, {bool done = false, bool required = true}) => {
  'id': id,
  'label': id,
  'channel': 'form',
  'state': done ? 'confirmed' : 'pending',
  'required': required,
  'confirmed_date': done ? '2026-09' : null,
};
Fields row({
  String id = 'one',
  String status = 'preparing',
  bool sent = false,
}) => {
  'id': id,
  'version': 1,
  'title': 'Analyste de données',
  'organization_label': 'Organisme de test',
  'status_code': status,
  'sent_confirmed': sent,
  'created_at': stamp,
  'updated_at': stamp,
  'steps': <Fields>[],
  'events': <Fields>[],
  'items': <Fields>[],
};

class _Profiles implements ProfileRepository {
  @override
  Future<Profile?> load(String accountId) async => Profile(
    goals: [Goal.employment],
    mobility: Mobility.anywhere,
    version: 1,
  );
  @override
  Future<Profile> save(String accountId, Profile draft) async => draft;
}

class _Offers implements OfferRepository {
  bool closed = false;
  @override
  Future<Library> load(String account) async => (
    serverTime: DateTime.parse(stamp),
    items: [
      (
        offer: Offer(
          key: (id: 'p', personal: true),
          title: 'Analyste de données',
          created: DateTime.parse(stamp),
          closed: closed,
        ),
        added: null,
      ),
    ],
  );
  @override
  Future<Bookmark> mark(
    String account,
    OfferKey key,
    bool wanted, {
    bool acceptLoss = false,
  }) async => (added: null, removed: false);
  @override
  Future<SavedOffer> save(String account, Fields draft) async =>
      throw UnimplementedError();
}

class _Repo implements ApplicationRepository {
  Future<Statistics> Function(String period)? report;
  @override
  Future<Statistics> statistics(String account, String period) async {
    expect(account, FakeAuth.user.id);
    if (report == null) throw TrackingFailure.setup;
    return report!(period);
  }

  final rows = <String, Fields>{};
  final calls = <Fields>[];
  Completer<void>? hold;
  TrackingFailure? failure;
  @override
  Future<List<Dossier>> load(String account) async {
    await hold?.future;
    if (failure != null) throw failure!;
    return rows.values.map(Dossier.new).toList();
  }

  @override
  Future<Dossier> change(
    String account,
    String operation,
    Fields payload,
  ) async {
    expect(account, FakeAuth.user.id);
    expect(operation.length, 36);
    calls.add(payload);
    if (failure != null) throw failure!;
    final id = payload['id'] ?? 'd${rows.length}';
    final action = payload['action'];
    final current = rows[id] ?? row(id: id);
    final data = {...current, 'version': current['version'] + 1};
    if (action == 'create') {
      data['title'] = payload['title'] ?? current['title'];
      data['personal_offer_id'] = payload['personal_offer_id'];
      data['status_code'] = payload['initial'] ?? 'preparing';
      data['sent_confirmed'] = payload['initial'] == 'sent';
    } else if (action == 'step') {
      data['steps'] = [...(current['steps'] as List), step(payload['label'])];
    } else if (action == 'confirm') {
      data['steps'] = [step(payload['child'], done: true)];
      data['sent_confirmed'] = true;
      data['status_code'] = 'sent';
    } else if (action == 'archive') {
      data['archived_at'] = payload['archived'] ? stamp : null;
    } else if (action == 'status') {
      data['status_code'] = payload['status'];
    }
    rows[id] = data;
    return Dossier(data);
  }
}

void main() {
  test('Dimensions des preuves, limites et images disproportionnées', () {
    expect(LocalProof.validSize(8000, 5000), isTrue);
    expect(LocalProof.validSize(8000, 5001), isFalse);
    expect(LocalProof.validSize(1, 999999), isFalse);
    expect(LocalProof.validSize(12001, 1), isFalse);
    expect(LocalProof.validSize(0, 500), isFalse);
  });
  late _Repo repo;
  setUp(() => repo = _Repo());
  test('Les 19 états distinguent situation actuelle et dépôt complet', () {
    expect(Progress.values.length, 19);
    final d = Dossier(
      row(status: 'partial')
        ..['steps'] = [
          step('A', done: true),
          step('B'),
          step('C', required: false),
        ],
    );
    expect(d.progress, '1/2');
    expect(d.canSelect(Progress.sent), isFalse);
    expect(d.canSelect(Progress.interview), isFalse);
    expect(d.canSelect(Progress.abandoned), isTrue);
    final withdrawn = Dossier(row(status: 'withdrawn', sent: true));
    expect(withdrawn.sent, isTrue);
    expect(withdrawn.active, isFalse);
    expect(withdrawn.canSelect(Progress.abandoned), isFalse);
  });
  test(
    'Sans réponse est proposé seulement avec une date exacte et un délai',
    () {
      final r = row(status: 'sent', sent: true)..['followup_delay_days'] = 8;
      for (final d in [null, '2025', '2025-07']) {
        expect(Dossier(r..['sent_date'] = d).checkDate, isNull);
      }
      final dossier = Dossier(r..['sent_date'] = '2025-07-01');
      expect(dossier.checkDue(DateTime.utc(2025, 7, 8)), isFalse);
      expect(dossier.checkDue(DateTime.utc(2025, 7, 9)), isTrue);
      expect(dossier.status, Progress.sent);
    },
  );
  test('Correction et second entretien restent distincts', () {
    Fields meeting(String id, String ref, [String? correction]) => {
      'id': id,
      'event_ref': ref,
      'event_kind': 'status',
      'recorded_at': stamp,
      'source': 'Appel',
      'new_status': 'interview',
      'correction_of': correction,
    };
    final dossier = Dossier(
      row(status: 'interview', sent: true)
        ..['events'] = [
          meeting('3', 'B'),
          meeting('2', 'A', '1'),
          meeting('1', 'A'),
        ],
    );
    expect(dossier.activities.map((e) => e.id), ['3', '2']);
    expect(dossier.history.length, 3);
  });
  test('La session détruite ignore une lecture tardive', () async {
    repo.rows['one'] = row();
    repo.hold = Completer();
    final model = ApplicationController(repo, FakeAuth.user.id);
    final f = model.reload();
    model.dispose();
    repo.hold!.complete();
    await f;
    expect(model.all, isEmpty);
  });
  test(
    'Une coupure bloque le rejeu aveugle et ne fabrique aucune réussite',
    () async {
      final model = ApplicationController(repo, FakeAuth.user.id);
      await model.reload();
      repo.failure = TrackingFailure.unavailable;
      for (int i = 0; i < 2; i++) {
        await expectLater(
          model.change({'action': 'create'}),
          throwsA(TrackingFailure.uncertain),
        );
      }
      expect(repo.calls.length, 1);
      expect(model.all, isEmpty);
      model.dispose();
    },
  );
  test(
    'Une offre clôturée liée reste visible après le retrait du signet',
    () async {
      repo.rows['one'] = row()
        ..['personal_offer_id'] = 'p'
        ..['archived_at'] = stamp;
      final model = ApplicationController(repo, FakeAuth.user.id);
      final offers = OfferController(
        _Offers()..closed = true,
        FakeAuth.user.id,
        applications: model,
      );
      await offers.reload();
      const key = (id: 'p', personal: true);
      expect(offers.find(key), isNull);
      await model.reload();
      await offers.mark(key, false);
      expect(offers.find(key), isNotNull);
      expect(offers.catalog, isEmpty);
      expect(model.similar('  ANALYSTE de donnees ', null)?.id, 'one');
      offers.dispose();
      model.dispose();
    },
  );

  test(
    'RPC paginées, compte attendu, version et refus de réponse étrangère',
    () async {
      final sent = <Fields>[];
      var owner = 'A';
      final client = SupabaseClient(
        'https://example.invalid',
        'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          http.Response response(Fields value) => http.Response(
            jsonEncode(value),
            200,
            request: request,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
          if (request.url.path == '/auth/v1/token') {
            return response({
              'user': {'id': 'A', 'app_metadata': <String, dynamic>{}},
              'access_token': 'test',
              'refresh_token': 'test',
              'token_type': 'bearer',
              'expires_in': 3600,
            });
          }
          final params = jsonDecode(request.body) as Fields;
          sent.add(params);
          if (request.url.pathSegments.last == 'read_my_statistics') {
            return response({
              ...sampleReport(params['period']),
              'owner_id': owner,
            });
          }
          if (request.url.pathSegments.last == 'change_my_application') {
            return response({
              'owner_id': owner,
              'application': row()..['version'] = 2,
            });
          }
          return response({
            'owner_id': owner,
            'more': params['before_id'] == null,
            'applications': [
              row(id: params['before_id'] == null ? 'one' : 'two'),
            ],
          });
        }),
      );
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'test@example.invalid',
        password: 'test',
      );
      final data = SupabaseApplicationRepository(client);
      final page = await data.load('A');
      expect(page.map((d) => d.id), ['one', 'two']);
      expect(sent.last['before_id'], 'one');
      final changed = await data.change(
        'A',
        'key',
        page.first.command({'action': 'status', 'status': 'planned'}),
      );
      expect(changed.version, 2);
      expect(sent.last['operation'], 'key');
      expect(sent.last['expected_account'], 'A');
      await expectLater(data.load('B'), throwsA(TrackingFailure.session));
      expect((await data.statistics('A', '30')).replies, 4);
      expect(sent.last, {'period': '30', 'expected_account': 'A'});
      await expectLater(
        data.statistics('B', 'all'),
        throwsA(TrackingFailure.session),
      );
      owner = 'B';
      await expectLater(
        data.statistics('A', 'all'),
        throwsA(TrackingFailure.session),
      );
      await expectLater(data.load('A'), throwsA(TrackingFailure.session));
    },
  );

  Future<void> launch(
    WidgetTester t, {
    bool compact = false,
    bool dark = false,
  }) async {
    await previewFonts(t);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = compact ? const Size(320, 640) : const Size(412, 860);
    t.platformDispatcher.platformBrightnessTestValue = dark
        ? Brightness.dark
        : Brightness.light;
    t.platformDispatcher.textScaleFactorTestValue = compact ? 1.75 : 1;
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
        key: const ValueKey('preview'),
        child: RoLeapApp(
          service: auth,
          profiles: _Profiles(),
          offers: _Offers(),
          applications: repo,
          links: auth.links.stream,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text).evaluate().isEmpty
        ? find.byTooltip(text).last
        : find.text(text).last;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> list(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey(Destination.applications)));
    await t.pumpAndSettle();
  }

  for (final (dark, compact) in [(false, false), (true, false), (true, true)]) {
    testWidgets(
      'Bilan, effectifs, comparaison et période vide · sombre $dark, compact $compact',
      (t) async {
        repo.rows['one'] = row(status: 'sent', sent: true)
          ..['steps'] = [step('Dépôt', done: true)..['confirmed_date'] = null];
        repo.report = (p) async => Statistics.fromJson(
          sampleReport(p, missing: repo.calls.isEmpty),
          p,
        );
        await launch(t, dark: dark, compact: compact);
        expect(find.text('Réponses'), findsOneWidget);
        await tap(t, 'Statistiques');
        expect(find.text('10 envois complets'), findsOneWidget);
        final suffix = '$dark-$compact';
        await snap(t, 'bilan-$suffix');
        await tap(t, 'Indicateurs');
        expect(find.text('2 / 1'), findsOneWidget);
        await snap(t, 'indicateurs-$suffix');
        await tap(t, 'Retour');
        await tap(t, 'Taux et effectifs');
        for (final text in [
          '4 sur 10',
          '2 sur 10',
          '1 sur 10',
          '40 %',
          '20 %',
          '10 %',
        ]) {
          expect(find.text(text), findsOneWidget);
        }
        await snap(t, 'taux-$suffix');
        await tap(t, 'Retour');
        await tap(t, 'Évolution');
        expect(find.text('+2'), findsOneWidget);
        expect(find.text('+25 %'), findsOneWidget);
        await snap(t, 'evolution-$suffix');
        await tap(t, 'Retour');
        await tap(t, '7 jours');
        expect(find.text('Taux indisponibles'), findsOneWidget);
        expect(find.text('0 %'), findsNothing);
        await snap(t, 'vide-$suffix');
        await tap(t, 'Évolution');
        expect(find.textContaining('Pourcentage indisponible'), findsOneWidget);
        await tap(t, 'Retour');
        await tap(t, 'Changer de période');
        await tap(t, 'Tout l’historique');
        expect(find.text('11 envois complets'), findsOneWidget);
        await tap(t, 'Une date à préciser');
        await tap(t, 'Analyste de données');
        expect(find.textContaining('ne remplace pas'), findsOneWidget);
        await snap(t, 'correction-$suffix');
        await tap(t, 'Mois ou année');
        await t.enterText(find.byType(TextFormField).last, '2025');
        await t.pumpAndSettle();
        await tap(t, 'Choisir');
        await tap(t, 'Enregistrer la date');
        expect(repo.calls.single, containsPair('child', 'Dépôt'));
        expect(repo.calls.single['date'], '2025');
        expect(repo.calls.single['action'], 'confirm');
        expect(find.textContaining('Aucune date à préciser'), findsOneWidget);
        await tap(t, 'Retour');
        await tap(t, 'Retour');
        await list(t);
        await tap(t, 'Statistiques');
        expect(find.text('10 envois complets'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'Bilan indisponible, nouvelle lecture et réponses dans le désordre',
    (t) async {
      await launch(t);
      await tap(t, 'Statistiques');
      expect(find.textContaining('pas encore configurées'), findsOneWidget);
      expect(find.text('Taux indisponibles'), findsNothing);
      final delayed = Completer<Statistics>();
      repo.report = (p) async =>
          p == '7' ? delayed.future : Statistics.fromJson(sampleReport(p), p);
      await tap(t, 'Réessayer');
      await tap(t, '7 jours');
      expect(find.text('Chargement du bilan…'), findsOneWidget);
      await tap(t, 'Tout');
      delayed.complete(Statistics.fromJson(sampleReport('7'), '7'));
      await t.pumpAndSettle();
      expect(find.text('11 envois complets'), findsOneWidget);
      await tap(t, 'Mois ou année');
      await tap(t, 'Mois ou année');
      await t.enterText(find.byType(TextFormField).last, '2025');
      await t.pumpAndSettle();
      await tap(t, 'Choisir');
      expect(find.text('ANNÉE 2025'), findsOneWidget);
    },
  );

  testWidgets(
    'Une consultation reste neutre puis une préparation ouvre un seul dossier',
    (t) async {
      await launch(t);
      await tap(t, 'Mes ajouts');
      await tap(t, 'Analyste de données');
      expect(repo.calls, isEmpty);
      await tap(t, 'Préparer ma candidature');
      expect(repo.calls.single['personal_offer_id'], 'p');
      await tap(t, 'Retour');
      await tap(t, 'Voir ma candidature');
      expect(repo.calls.length, 1);
      await tap(t, 'Préparer les démarches');
      await tap(t, 'Ajouter une démarche');
      await tap(t, 'Ajouter la démarche');
      expect(repo.calls.last['action'], 'step');
      await tap(t, 'Confirmer le dépôt');
      expect(repo.calls.length, 2);
      await snap(t, 'confirmation');
      await tap(t, 'Confirmer la dernière démarche');
      expect(repo.calls.last['declared'], isTrue);
      expect(find.text('Envoyée'), findsOneWidget);
    },
  );
  testWidgets('Saisie ancienne, annulation puis confirmation sans date', (
    t,
  ) async {
    await launch(t);
    await list(t);
    await tap(t, 'Suivre une candidature');
    await tap(t, 'Reprendre une candidature');
    await t.enterText(find.byType(TextFormField).first, 'Stage');
    await t.pumpAndSettle();
    await tap(t, 'Enregistrer le suivi');
    await tap(t, 'Annuler');
    expect(repo.calls, isEmpty);
    await tap(t, 'Enregistrer le suivi');
    await tap(t, 'Confirmer le dépôt complet');
    expect(repo.calls.single['date'], isNull);
    expect(repo.calls.single['declared'], isTrue);
    expect(find.text('Ma candidature'), findsOneWidget);
  });
  testWidgets('Saisie rapide, deux lignes confirmées et une à vérifier', (
    t,
  ) async {
    repo.rows['one'] = row();
    await launch(t);
    await list(t);
    await tap(t, 'Ajouter une candidature');
    await tap(t, 'En saisir plusieurs');
    await tap(t, 'Ajouter une ligne');
    final fields = find.byType(TextFormField);
    for (final (i, title) in [
      'Poste A',
      'Analyste de données',
      'Poste B',
    ].indexed) {
      await t.ensureVisible(fields.at(i * 2));
      await t.enterText(fields.at(i * 2), title);
      await t.pumpAndSettle();
    }
    await tap(t, 'Enregistrer les dossiers prêts');
    expect(repo.calls.map((f) => f['title']), ['Poste A', 'Poste B']);
    expect(find.text('Vérifier cette ligne'), findsOneWidget);
    await tap(t, 'Vérifier cette ligne');
    await tap(t, 'Créer une nouvelle tentative');
    expect(repo.calls.last['previous_attempt_id'], 'one');
  });
  for (final compact in [false, true]) {
    testWidgets(
      'Suivi, pièces, historique, filtres et archives · compact $compact',
      (t) async {
        repo.rows['one'] = row(
          status: 'partial',
        )..['steps'] = [step('Formulaire', done: true), step('Dépôt physique')];
        await launch(t, compact: compact, dark: compact);
        await snap(t, 'home-$compact');
        await list(t);
        await snap(t, 'list-$compact');
        await tap(t, 'Filtres');
        await tap(t, 'Afficher les dossiers');
        await tap(t, 'Analyste de données');
        await snap(t, 'detail-$compact');
        await tap(t, 'Pièces et conditions');
        await tap(t, 'Ajouter une pièce');
        await t.enterText(find.byType(TextFormField).first, 'Diplôme');
        await t.pumpAndSettle();
        await tap(t, 'Ajouter à ma liste');
        expect(repo.calls.last['kind'], 'document');
        await tap(t, 'Retour');
        await tap(t, 'Historique');
        await tap(t, 'Retour');
        await tap(t, 'Archiver le dossier');
        await tap(t, 'Archiver');
        await tap(t, 'Retour');
        await tap(t, 'Archives');
        await tap(t, 'Analyste de données');
        await tap(t, 'Restaurer le dossier');
        expect(repo.calls.last['archived'], isFalse);
        expect(find.text('Envoi partiel'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Une proposition reste en réflexion tant que la décision n’est pas confirmée',
    (t) async {
      repo.rows['one'] = row(status: 'proposal', sent: true);
      await launch(t);
      await tap(t, 'Reprendre le dossier');
      await tap(t, 'Indiquer ma décision');
      await tap(t, 'Confirmer mon acceptation');
      await tap(t, 'Annuler');
      expect(repo.calls, isEmpty);
      await tap(t, 'Confirmer mon acceptation');
      await tap(t, 'Oui, offre acceptée');
      expect(repo.calls.single['status'], 'accepted');
      expect(repo.calls.single['declared'], isTrue);
    },
  );

  testWidgets('Les pièces restent sur le téléphone et sont séparées par compte', (
    t,
  ) async {
    const a = '00000000-0000-4000-8000-000000000001';
    const b = '00000000-0000-4000-8000-000000000002';
    const stepId = '10000000-0000-4000-8000-000000000001';
    const channel = MethodChannel('roleap/proof');
    final dir = await t.runAsync(
      () => Directory.systemTemp.createTemp('roleap-proof-test-'),
    );
    final messenger = t.binding.defaultBinaryMessenger;
    final image = (await t.runAsync(
      () => rootBundle.load('assets/roleap/motif_ia.png'),
    ))!.buffer.asUint8List();
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => switch (call.method) {
        'directory' => dir!.path,
        'choose' => image,
        _ => throw StateError('Appel inattendu'),
      },
    );
    addTearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      if (dir != null) await dir.delete(recursive: true);
    });
    Future<void> settleUntil(String label) async {
      for (var n = 0; n < 60; n++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pumpAndSettle();
        if (find.text(label).evaluate().isNotEmpty &&
            (label != 'Ajouter une preuve' ||
                t
                        .widget<OutlinedButton>(find.byType(OutlinedButton))
                        .onPressed !=
                    null)) {
          return;
        }
      }
      fail(
        'Commande introuvable · $label · ${t.widgetList<Text>(find.byType(Text)).map((w) => w.data)}',
      );
    }

    Future<void> show(String account) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LocalProof(
              key: ValueKey(account),
              account: account,
              step: stepId,
            ),
          ),
        ),
      );
    }

    await show(a);
    await settleUntil('Ajouter une preuve');
    await t.tap(find.text('Ajouter une preuve'));
    await settleUntil('Voir la preuve');
    await show(b);
    await settleUntil('Ajouter une preuve');
    expect(find.text('Voir la preuve'), findsNothing);
    await show(a);
    await settleUntil('Voir la preuve');
    await tap(t, 'Retirer la preuve');
    await tap(t, 'Retirer de ce téléphone');
    await settleUntil('Ajouter une preuve');
    expect(await t.runAsync(() => dir!.list().isEmpty), isTrue);
  });

  testWidgets('Du silence à un entretien sans nouveau dépôt', (t) async {
    repo.rows['one'] = row(status: 'silent', sent: true);
    await launch(t, dark: true);
    await tap(t, 'Reprendre le dossier');
    await tap(t, 'J’ai reçu une réponse');
    await snap(t, 'interview');
    await tap(t, 'Enregistrer l’entretien');
    expect(repo.calls.single['status'], 'interview');
    expect(find.text('Entretien'), findsOneWidget);
  });
}
