import 'package:supabase_flutter/supabase_flutter.dart';

import '../../statistics/domain/statistics.dart';
import '../domain/application.dart';

class SupabaseApplicationRepository implements ApplicationRepository {
  SupabaseApplicationRepository(this.client);
  final SupabaseClient client;
  Future<Fields> _call(String user, String name, Fields params) async {
    void verify() {
      if (client.auth.currentUser?.id != user) throw TrackingFailure.session;
    }

    verify();
    try {
      final row = await client
          .rpc<Fields>(name, params: {'expected_account': user, ...params})
          .timeout(const Duration(seconds: 25));
      verify();
      if (row['owner_id'] != user) throw TrackingFailure.session;
      return row;
    } on PostgrestException catch (e) {
      throw switch (e.code) {
        'PGRST202' => TrackingFailure.setup,
        '42501' || 'PGRST301' || 'PGRST303' => TrackingFailure.session,
        'PT409' || '23505' || '23503' => TrackingFailure.conflict,
        '22023' ||
        '23514' ||
        '23502' ||
        '22P02' ||
        '22007' ||
        '22008' => TrackingFailure.invalid,
        _ => TrackingFailure.unavailable,
      };
    }
  }

  @override
  Future<Statistics> statistics(String account, String period) async {
    final data = await _call(account, 'read_my_statistics', {'period': period});
    return Statistics.fromJson(data, period);
  }

  @override
  Future<List<Dossier>> load(String account) async {
    final data = <String, Dossier>{};
    Fields cursor = {};
    while (true) {
      final response = await _call(account, 'read_my_applications', cursor);
      final page = (response['applications'] as List).cast<Fields>();
      for (final row in page) {
        final dossier = Dossier(row);
        if (data.containsKey(dossier.id)) throw TrackingFailure.unavailable;
        data[dossier.id] = dossier;
      }
      if (!(response['more'] as bool)) return data.values.toList();
      if (page.isEmpty) throw TrackingFailure.unavailable;
      cursor = {
        'before_time': page.last['created_at'],
        'before_id': page.last['id'],
      };
    }
  }

  @override
  Future<Dossier> change(
    String account,
    String operation,
    Fields payload,
  ) async {
    final result = await _call(account, 'change_my_application', {
      'operation': operation,
      'payload': payload,
    });
    final saved = Dossier(result['application'] as Fields);
    if (payload['id'] != null &&
        (saved.id != payload['id'] ||
            saved.version < (payload['version'] as int) ||
            (saved.version == payload['version'] &&
                payload['action'] != 'confirm'))) {
      throw TrackingFailure.uncertain;
    }
    return saved;
  }
}
