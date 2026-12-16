/// Les codes persistés restent indépendants des libellés de l'interface.
enum Goal {
  employment('Emploi'),
  internship('Stage'),
  apprenticeship('Alternance'),
  freelance('Freelance'),
  civilService('Concours administratifs'),
  scholarship('Bourses d’études'),
  training('Formations'),
  international('Programmes internationaux'),
  volunteering('Volontariat');

  const Goal(this.label);
  final String label;
}

enum Mobility { places, anywhere, remote }

enum Urgency { soon, flexible }

/// Le lieu de résidence est facultatif et distinct des destinations visées.
enum Detail {
  displayName('Nom affiché', 80),
  residence('Lieu de résidence', 120),
  occupation('Métier recherché', 120),
  bio('Présentation', 500),
  experience('Expériences', 2000),
  education('Études et formations', 2000),
  skills('Compétences', 1000);

  const Detail(this.label, this.limit);
  final String label;
  final int limit;
}

/// Le premier objectif est toujours le principal. Une liste vide représente
/// un choix explicite d'exploration, jamais une sélection inachevée.
final class Profile {
  Profile({
    required List<Goal> goals,
    required this.mobility,
    List<String> places = const [],
    this.includeRemote = false,
    this.urgency,
    this.showHelp = true,
    Map<Detail, String> details = const {},
    this.version = 0,
  }) : goals = List.unmodifiable(goals),
       places = List.unmodifiable(places),
       details = Map.unmodifiable(details) {
    if (version < 0 ||
        goals.toSet().length != goals.length ||
        (mobility == Mobility.places) != places.isNotEmpty ||
        (mobility == Mobility.remote && includeRemote) ||
        places.length > 20 ||
        places.map((p) => p.toLowerCase()).toSet().length != places.length ||
        places.any((p) => p.trim().isEmpty || p.runes.length > 100) ||
        details.entries.any((e) => e.value.runes.length > e.key.limit)) {
      throw const FormatException('Choix incomplets ou incohérents.');
    }
  }

  final List<Goal> goals;
  final Mobility mobility;
  final List<String> places;
  final bool includeRemote;
  final Urgency? urgency;
  final Map<Detail, String> details;
  final bool showHelp;
  final int version;
  bool get exploring => goals.isEmpty;

  String get goalSummary => switch (goals.length) {
    0 => 'Toutes les catégories',
    1 => goals.first.label,
    2 => '${goals.first.label} et ${goals.last.label.toLowerCase()}',
    _ => '${goals.first.label} et ${goals.length - 1} autres objectifs',
  };

  String get area => switch (mobility) {
    Mobility.places => places.join(' · '),
    Mobility.anywhere => 'Toutes les destinations',
    Mobility.remote => 'À distance uniquement',
  };

  // Un changement de priorités peut aussi effacer l'urgence. Les autres
  // éditions doivent au contraire conserver sa valeur, y compris son absence.
  Profile change({
    ({List<Goal> goals, Urgency? urgency})? priorities,
    Mobility? mobility,
    List<String>? places,
    bool? includeRemote,
    Map<Detail, String>? details,
    bool? showHelp,
    int? version,
  }) => Profile(
    goals: priorities?.goals ?? goals,
    urgency: priorities == null ? urgency : priorities.urgency,
    mobility: mobility ?? this.mobility,
    places: places ?? this.places,
    includeRemote: includeRemote ?? this.includeRemote,
    details: details ?? this.details,
    showHelp: showHelp ?? this.showHelp,
    version: version ?? this.version,
  );
}

enum ProfileFailure implements Exception {
  conflict,
  invalid,
  unavailable,
  session,
  setup,
}

abstract interface class ProfileRepository {
  Future<Profile?> load(String accountId);
  Future<Profile> save(String accountId, Profile draft);
}
