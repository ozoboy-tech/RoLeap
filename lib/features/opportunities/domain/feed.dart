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
    this.occupation = '',
    this.mode,
    this.publishedSince,
    this.experience,
    this.amount,
    this.currency,
    this.period,
  });
  final Profile? profile;
  final Goal? category;
  final String query, place;
  final bool paid, remote;
  final String occupation;
  final Mode? mode;
  final DateTime? publishedSince;
  final int? experience, amount;
  final String? currency;
  final PayPeriod? period;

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
        offer.occupation,
        offer.byline,
        offer.description,
        offer.category?.label,
      ].nonNulls.join(' '),
    );
    if (!normalize(query).split(' ').every(words.contains)) return Match.no;

    var uncertain = false;
    if (paid || amount != null) {
      if (offer.pay == Pay.unpaid) return Match.no;
      uncertain = offer.pay == Pay.unknown;
    }
    if (amount != null) {
      if (offer.currency != currency || offer.payPeriod != period) {
        uncertain = true;
      } else if (offer.amountMax != null && offer.amountMax! < amount!) {
        return Match.no;
      } else if (offer.amountMin == null || offer.amountMin! < amount!) {
        uncertain = true;
      }
    }
    if (occupation.isNotEmpty) {
      final job = normalize(offer.occupation ?? offer.title);
      if (!normalize(occupation).split(' ').every(job.contains)) {
        if (offer.occupation != null) return Match.no;
        uncertain = true;
      }
    }
    if (experience != null) {
      if (offer.experienceMin == null) {
        uncertain = true;
      } else if (offer.experienceMin! > experience!) {
        return Match.no;
      }
    }
    if (publishedSince != null) {
      if (offer.published == null) {
        uncertain = true;
      } else if (offer.published!.isBefore(publishedSince!)) {
        return Match.no;
      }
    }
    if (mode != null && mode != offer.mode) {
      if (offer.mode != null) return Match.no;
      uncertain = true;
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
    if (match(offer) == Match.uncertain) {
      final missing = [
        if (paid && offer.pay == Pay.unknown) 'rémunération',
        if (amount != null &&
            (offer.currency != currency ||
                offer.payPeriod != period ||
                (offer.amountMin ?? 0) < amount!))
          'montant comparable',
        if (experience != null && offer.experienceMin == null) 'expérience',
        if (publishedSince != null && offer.published == null)
          'date de publication',
        if (mode != null && offer.mode == null) 'mode de travail',
        if (occupation.isNotEmpty &&
            offer.occupation == null &&
            !normalize(occupation)
                .split(' ')
                .every(normalize(offer.title).contains))
          'métier',
      ];
      return 'À vérifier · ${missing.isEmpty ? 'mobilité ou lieu' : missing.join(', ')}';
    }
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
    if (order == Order.relevance && query.trim().isNotEmpty) {
      final tokens = normalize(query).split(' ');
      int rank(Offer item) {
        final title = normalize(item.title);
        return tokens.where(title.contains).length;
      }

      final result = rank(b).compareTo(rank(a));
      if (result != 0) return result;
    }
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
    final byDate = (b.published ?? b.created).compareTo(
      a.published ?? a.created,
    );
    return byDate != 0 ? byDate : a.key.id.compareTo(b.key.id);
  }
}
