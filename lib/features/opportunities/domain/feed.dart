import '../../profile/domain/profile.dart';
import 'offer.dart';

enum Match { yes, uncertain, no }

enum Order {
  relevance('Pertinence'),
  recent('Plus récentes'),
  deadline('Date limite');

  const Order(this.label);
  final String label;
}

// Comparaison de mots entiers pour les villes et pays. Pas de géolocalisation
// déduite d'un nom d'organisme, ni de destination inventée pour un télétravail.
String normalize(String text) {
  var result = text.toLowerCase().replaceAll('œ', 'oe');
  const accents = 'àâäçéèêëîïôöùûüÿ';
  const plain = 'aaaceeeeiioouuuy';
  for (var i = 0; i < accents.length; i++) {
    result = result.replaceAll(accents[i], plain[i]);
  }
  return result
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();
}

class Feed {
  Feed({
    this.profile,
    this.category,
    this.query = '',
    this.place = '',
    this.paid = false,
    this.remote = false,
  });
  final Profile? profile;
  final Goal? category;
  final String query, place;
  final bool paid, remote;

  Match match(Offer offer) {
    final p = profile;
    if (offer.personal ||
        (category != null && offer.category != category) ||
        (p != null && !p.exploring && !p.goals.contains(offer.category))) {
      return Match.no;
    }
    final words = normalize(
      [
        offer.title,
        offer.byline,
        offer.description,
        offer.category?.label,
      ].nonNulls.join(' '),
    );
    if (!normalize(query).split(' ').every(words.contains)) return Match.no;

    var uncertain = false;
    if (paid) {
      if (offer.pay == Pay.unpaid) return Match.no;
      uncertain = offer.pay == Pay.unknown;
    }
    final distance = offer.mode == Mode.remote;
    if (remote || p?.mobility == Mobility.remote) {
      if (!distance && offer.mode != null) return Match.no;
      if (offer.mode == null) uncertain = true;
    }
    final area = normalize([offer.location, offer.country].nonNulls.join(' '));
    bool contains(String value) => ' $area '.contains(' ${normalize(value)} ');
    if (place.trim().isNotEmpty && !contains(place)) {
      if (area.isNotEmpty) return Match.no;
      uncertain = true;
    }
    if (p != null &&
        p.mobility == Mobility.places &&
        !(p.includeRemote && distance)) {
      if (distance && !p.includeRemote) return Match.no;
      if (!p.places.any(contains)) {
        if (area.isNotEmpty && !(p.includeRemote && offer.mode == null)) {
          return Match.no;
        }
        uncertain = true;
      }
    }
    return uncertain ? Match.uncertain : Match.yes;
  }

  String reason(Offer offer) {
    if (match(offer) == Match.uncertain) return 'Un critère reste à confirmer.';
    final p = profile;
    if (p == null) return '';
    return [
      if (!p.exploring)
        p.goals.first == offer.category
            ? 'Objectif principal'
            : 'Autre objectif choisi',
      if (offer.mode == Mode.remote &&
          (p.includeRemote || p.mobility == Mobility.remote))
        'À distance'
      else if (p.mobility == Mobility.places)
        'Zone choisie',
    ].join(' · ');
  }

  int compare(Offer a, Offer b, Order order) {
    if (order == Order.relevance && profile != null) {
      final goals = profile!.goals;
      final rank = goals
          .indexOf(a.category!)
          .compareTo(goals.indexOf(b.category!));
      if (rank != 0) return rank;
    }
    if (order == Order.deadline) {
      final delta = (a.end?.millisecondsSinceEpoch ?? 8640000000000000)
          .compareTo(b.end?.millisecondsSinceEpoch ?? 8640000000000000);
      if (delta != 0) return delta;
    }
    return (b.published ?? b.created).compareTo(a.published ?? a.created);
  }
}
