import 'package:supabase_flutter/supabase_flutter.dart';

import '../../profile/domain/profile.dart';
import '../domain/offer.dart';
import '../domain/search.dart';

typedef _Row = Map<String, dynamic>;

class SupabaseOfferRepository implements OfferRepository, SearchRepository {
  SupabaseOfferRepository(this.client);
  final SupabaseClient client;

  // Vérifier les deux côtés d'un changement de session, même si une requête
  // précédente se termine après la connexion d'une autre personne.
  Future<_Row> _rpc(String account, String name, _Row params) async {
    void check() {
      if (client.auth.currentUser?.id != account) throw OfferFailure.session;
    }

    check();
    try {
      final result = await client
          .rpc<_Row>(name, params: {'expected_account': account, ...params})
          .timeout(const Duration(seconds: 25));
      check();
      if (result['owner_id'] != account) throw OfferFailure.session;
      return result;
    } on PostgrestException catch (e) {
      throw switch (e.code) {
        'PT409' => OfferFailure.conflict,
        'PGRST202' => OfferFailure.setup,
        '42501' || 'PGRST301' || 'PGRST303' => OfferFailure.session,
        '22023' ||
        '23514' ||
        '22P02' ||
        '22007' ||
        '22008' => OfferFailure.invalid,
        _ => OfferFailure.unavailable,
      };
    }
  }

  @override
  Future<SearchLibrary> searches(String account, {SearchJson? change}) async {
    final row = await _rpc(
      account,
      change == null ? 'read_my_searches' : 'change_my_search',
      {'payload': ?change},
    );
    return SearchLibrary.fromJson(row);
  }

  @override
  Future<Library> load(String account) async {
    final items = <OfferKey, SavedOffer>{};
    _Row cursor = {};
    // Le catalogue initial reste petit. Publier seulement une lecture complète
    // pour ne jamais afficher un total partiel après une erreur réseau.
    while (true) {
      final row = await _rpc(account, 'read_my_offers', cursor);
      final page = (row['offers'] as List).cast<_Row>();
      for (final value in page) {
        final item = decode(value);
        if (items.containsKey(item.offer.key)) throw OfferFailure.unavailable;
        items[item.offer.key] = item;
      }
      if (!(row['more'] as bool)) {
        return (
          items: items.values.toList(),
          serverTime: _time(row['server_time'])!,
        );
      }
      if (page.isEmpty) throw OfferFailure.unavailable;
      cursor = {
        'before_time': page.last['created_at'],
        'before_id': page.last['id'],
      };
    }
  }

  @override
  Future<SavedOffer> save(String account, Map<String, dynamic> draft) async {
    final response = await _rpc(account, 'save_my_offer', {'payload': draft});
    final saved = decode(response['offer'] as _Row);
    if (!saved.offer.personal ||
        saved.offer.version != (draft['version'] as int) + 1 ||
        (draft['id'] != null && draft['id'] != saved.offer.key.id)) {
      throw OfferFailure.unavailable;
    }
    return saved;
  }

  @override
  Future<Bookmark> mark(
    String account,
    OfferKey key,
    bool wanted, {
    bool acceptLoss = false,
  }) async {
    final row = await _rpc(account, 'set_my_favorite', {
      'target': key.id,
      'personal': key.personal,
      'wanted': wanted,
      'accept_loss': acceptLoss,
    });
    final added = _time(row['favorite_at']);
    final removed = row['removed'] as bool;
    if (!row.containsKey('favorite_at') ||
        wanted != (added != null) ||
        (wanted && removed)) {
      throw OfferFailure.unavailable;
    }
    return (added: added, removed: removed);
  }

  static DateTime? _time(dynamic raw) =>
      raw == null ? null : DateTime.parse(raw as String).toUtc();
  static DateTime? _day(dynamic raw) =>
      raw == null ? null : DateTime.parse('${raw}T00:00:00Z');

  static SavedOffer decode(Map<String, dynamic> row) {
    final personal = row['personal'] as bool;
    final goal = row['category_code'] as String?;
    if (!row.containsKey('favorite_at') ||
        (!personal &&
            (goal == null || !['open', 'closed'].contains(row['state'])))) {
      throw OfferFailure.unavailable;
    }
    return (
      added: _time(row['favorite_at']),
      offer: Offer(
        key: (personal: personal, id: row['id'] as String),
        version: personal ? row['version'] as int : 0,
        title: row['title'] as String,
        created: _time(row['created_at'])!,
        organization: row['organization_label'],
        category: goal == null ? null : Goal.values.byName(goal),
        location: row['location'],
        country: row['country'],
        description: row['description'],
        source: row['source_note'],
        reference: row['url_text'],
        mode: row['remote_mode'] == null
            ? null
            : Mode.values.byName(row['remote_mode']),
        pay: personal ? Pay.unknown : Pay.values.byName(row['pay_state']),
        compensation: row['compensation'],
        duration: row['duration_label'],
        experience: row['experience_label'],
        occupation: row['occupation'],
        experienceMin: row['experience_min'],
        amountMin: row['amount_min'],
        amountMax: row['amount_max'],
        currency: row['currency'],
        payPeriod: row['pay_period'] == null
            ? null
            : PayPeriod.values.byName(row['pay_period']),
        deadline: _day(row['deadline']),
        instant: _time(row['deadline_at']),
        published: _time(row['published_at']),
        closed: row['state'] == 'closed',
        sources: personal
            ? []
            : [
                for (final s in (row['sources'] as List).cast<_Row>())
                  Publication(
                    s['source_name'],
                    s['public_url'],
                    official: s['is_official'],
                    available: s['available'],
                    deadline: _day(s['deadline']),
                    instant: _time(s['deadline_at']),
                    checked: _time(s['checked_at']),
                    published: _time(s['published_at']),
                  ),
              ],
        requirements: personal
            ? []
            : [
                for (final r in (row['requirements'] as List).cast<_Row>())
                  Requirement(
                    r['kind'],
                    r['label'],
                    r['necessity'],
                    r['source_quote'],
                  ),
              ],
      ),
    );
  }
}
