import '../../profile/domain/profile.dart';
import 'feed.dart';
import 'offer.dart';

typedef SearchJson = Map<String, dynamic>;

/// Brouillon de filtres. Une recherche conserve la portée choisie, jamais une
/// copie des données du profil. Les périodes glissent avec l'heure du serveur.
class Criteria {
  Criteria({this.personalized = true});
  bool personalized, paid = false, mixed = false;
  String query = '', place = '', occupation = '', currency = 'XOF';
  Goal? category;
  Mode? mode;
  int? days, experience, amount;
  PayPeriod period = PayPeriod.month;
  Order order = Order.relevance;

  Criteria.fromJson(SearchJson data)
    : personalized = data['profile'],
      paid = data['paid'],
      mixed = data['mixed'],
      query = data['query'],
      place = data['place'],
      occupation = data['occupation'],
      order = Order.values.byName(data['order']),
      days = data['days'],
      experience = data['experience'],
      amount = data['amount'],
      currency = data['currency'] ?? 'XOF',
      period = PayPeriod.values.byName(data['period'] ?? 'month'),
      category = data['category'] == null
          ? null
          : Goal.values.byName(data['category']),
      mode = data['mode'] == null ? null : Mode.values.byName(data['mode']) {
    if (data['v'] != 1) {
      throw const FormatException('Version de recherche inconnue');
    }
  }

  Criteria copy() => Criteria.fromJson(toJson());
  SearchJson toJson() => {
    'v': 1,
    'profile': personalized,
    'paid': paid || amount != null,
    'mixed': mixed,
    'query': query.trim(),
    'place': place.trim(),
    'occupation': occupation.trim(),
    'order': order.name,
    if (category != null) 'category': category!.name,
    if (mode != null) 'mode': mode!.name,
    if (days != null) 'days': days,
    if (experience != null) 'experience': experience,
    if (amount != null) ...{
      'amount': amount,
      'currency': currency,
      'period': period.name,
    },
  };

  Feed feed(Profile profile, DateTime now) => Feed(
    profile: personalized ? profile : null,
    category: category,
    query: query,
    place: place,
    paid: paid,
    mode: mode,
    occupation: occupation,
    experience: experience,
    amount: amount,
    currency: currency,
    period: period,
    publishedSince: days == null
        ? null
        : DateTime.utc(now.year, now.month, now.day - days! + 1),
  );

  Map<String, String> get labels => {
    if (query.trim().isNotEmpty) 'query': query.trim(),
    if (category != null) 'category': category!.label,
    if (occupation.isNotEmpty) 'occupation': occupation,
    if (place.isNotEmpty) 'place': place,
    if (mode != null) 'mode': mode!.label,
    if (days != null)
      'days': days == 1 ? 'Aujourd’hui' : '$days derniers jours',
    if (experience != null)
      'experience': experience == 0
          ? 'Débutant'
          : '$experience an${experience == 1 ? '' : 's'} d’expérience',
    if (paid) 'paid': 'Rémunéré',
    if (amount != null) 'amount': 'Dès $amount $currency / ${period.label}',
    if (mixed) 'mixed': 'Inclure les offres à vérifier',
  };
  String get summary =>
      [personalized ? 'Pour moi' : 'Explorer', ...labels.values].join(' · ');

  void remove(String key) {
    switch (key) {
      case 'query':
        query = '';
      case 'category':
        category = null;
      case 'occupation':
        occupation = '';
      case 'place':
        place = '';
      case 'mode':
        mode = null;
      case 'days':
        days = null;
      case 'experience':
        experience = null;
      case 'paid':
        paid = false;
        amount = null;
      case 'amount':
        amount = null;
      case 'mixed':
        mixed = false;
    }
  }
}

enum AlertFrequency {
  off('Sans alerte'),
  daily('Tous les jours'),
  weekly('Chaque semaine');

  const AlertFrequency(this.label);
  final String label;
}

class SavedSearch {
  SavedSearch.fromJson(SearchJson row)
    : id = row['id'],
      name = row['name'],
      version = row['version'],
      slot = row['slot'],
      filters = Criteria.fromJson(row['filters']),
      frequency = AlertFrequency.values.byName(row['frequency']);
  final String id, name;
  final int version;
  final int? slot;
  final Criteria filters;
  final AlertFrequency frequency;
  bool get active => slot != null;
  SearchJson command({required bool activate, SavedSearch? pause}) => {
    'id': id,
    'version': version,
    'name': name,
    'filters': filters.toJson(),
    'frequency': frequency.name,
    'active': activate,
    if (pause != null) ...{
      'pause_id': pause.id,
      'pause_version': pause.version,
      'confirmed': true,
    },
  };
}

class SearchLibrary {
  SearchLibrary.fromJson(SearchJson data)
    : searches = (data['searches'] as List)
          .cast<SearchJson>()
          .map(SavedSearch.fromJson)
          .toList(),
      enabled = data['health']['enabled'],
      healthy = data['health']['healthy'],
      checked = data['health']['last_check'] == null
          ? null
          : DateTime.parse(data['health']['last_check']).toUtc() {
    if (healthy < 0 ||
        healthy > enabled ||
        active.length > 5 ||
        active.map((s) => s.slot).toSet().length != active.length) {
      throw const FormatException('Liste incohérente');
    }
  }
  final List<SavedSearch> searches;
  final int enabled, healthy;
  final DateTime? checked;
  List<SavedSearch> get active => searches.where((s) => s.active).toList();
  bool get unavailable => enabled > 0 && healthy == 0;
  bool get partial => healthy > 0 && healthy < enabled;
}

abstract interface class SearchRepository {
  Future<SearchLibrary> searches(String account, {SearchJson? change});
}
