import '../../profile/domain/profile.dart';

// Deux tables différentes peuvent techniquement partager le même UUID.
typedef OfferKey = ({String id, bool personal});
typedef Bookmark = ({DateTime? added, bool removed});
typedef SavedOffer = ({Offer offer, DateTime? added});
typedef Library = ({List<SavedOffer> items, DateTime serverTime});

enum Pay { paid, unpaid, unknown }

enum PayPeriod {
  hour('heure'),
  day('jour'),
  month('mois'),
  year('an'),
  mission('mission');

  const PayPeriod(this.label);
  final String label;
}

enum Mode {
  remote('À distance'),
  hybrid('Hybride'),
  onsite('Sur place');

  const Mode(this.label);
  final String label;
}

class Publication {
  const Publication(
    this.name,
    this.link, {
    required this.official,
    required this.available,
    this.deadline,
    this.instant,
    this.checked,
    this.published,
  });
  final String name, link;
  final bool official, available;
  final DateTime? deadline, instant, checked, published;

  // Seuls les liens HTTPS du catalogue peuvent ouvrir le navigateur.
  Uri? get address {
    final uri = Uri.tryParse(link);
    if (!available ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443 ||
        RegExp(r'[\s\\]').hasMatch(link)) {
      return null;
    }
    return uri;
  }
}

class Requirement {
  const Requirement(this.kind, this.label, this.necessity, this.quote);
  final String kind, label, necessity;
  final String? quote;
  String get status => switch (necessity) {
    'required' => 'Obligatoire',
    'optional' => 'Facultatif',
    _ => 'À vérifier',
  };
}

class Offer {
  const Offer({
    required this.key,
    required this.title,
    required this.created,
    this.version = 0,
    this.organization,
    this.category,
    this.location,
    this.country,
    this.mode,
    this.source,
    this.reference,
    this.description,
    this.deadline,
    this.instant,
    this.published,
    this.closed = false,
    this.pay = Pay.unknown,
    this.compensation,
    this.duration,
    this.experience,
    this.occupation,
    this.experienceMin,
    this.amountMin,
    this.amountMax,
    this.currency,
    this.payPeriod,
    this.sources = const [],
    this.requirements = const [],
  });
  final OfferKey key;
  final String title;
  final DateTime created;
  final int version;
  final String? organization, location, country, description, source, reference;
  final Goal? category;
  final Mode? mode;
  final Pay pay;
  final String? compensation, duration, experience;
  final String? occupation, currency;
  final int? experienceMin, amountMin, amountMax;
  final PayPeriod? payPeriod;
  String? get payLabel {
    if (payPeriod == null || currency == null) return compensation;
    final range = amountMin == null
        ? 'Jusqu’à $amountMax'
        : amountMax == null
        ? 'Dès $amountMin'
        : amountMin == amountMax
        ? '$amountMin'
        : '$amountMin à $amountMax';
    return '$range $currency / ${payPeriod!.label}';
  }

  String? get experienceLabel => experienceMin == null
      ? experience
      : experienceMin == 0
      ? 'Débutants acceptés'
      : experienceMin == 1
      ? '1 an minimum'
      : '$experienceMin ans minimum';
  final DateTime? deadline, instant, published;
  final bool closed;
  final List<Publication> sources;
  final List<Requirement> requirements;
  bool get personal => key.personal;
  String get byline =>
      [organization, location, country].nonNulls.toSet().join(' · ');

  // La date sans heure inclut le dernier jour à Bamako (UTC).
  DateTime? get end => instant ?? deadline?.add(const Duration(days: 1));
  bool ended(DateTime now) => closed || (end != null && !end!.isAfter(now));

  bool get conflictingDates {
    final dates = <String>{};
    final times = <int>{};
    for (final s in sources) {
      final day = s.instant?.toUtc() ?? s.deadline;
      if (day != null) dates.add(day.toIso8601String().split('T').first);
      if (s.instant != null) times.add(s.instant!.millisecondsSinceEpoch);
    }
    return dates.length > 1 || times.length > 1;
  }
}

enum OfferFailure implements Exception {
  setup('Le service des opportunités n’est pas encore configuré.'),
  session(
    'Session indisponible. Reconnectez-vous pour retrouver vos annonces.',
  ),
  conflict(
    'Cette fiche a changé ou n’est plus accessible. Actualisez la liste.',
  ),
  invalid('Vérifiez le titre, les champs et la date limite.'),
  unavailable('Service inaccessible. Vérifiez votre connexion et réessayez.');

  const OfferFailure(this.message);
  final String message;
}

abstract interface class OfferRepository {
  Future<Library> load(String account);
  Future<SavedOffer> save(String account, Map<String, dynamic> draft);
  Future<Bookmark> mark(
    String account,
    OfferKey key,
    bool wanted, {
    bool acceptLoss = false,
  });
}
