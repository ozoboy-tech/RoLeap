import 'dart:math';

// Cette clé identifie une tentative, jamais un compte ni une session.
// La base génère elle-même l'identifiant définitif de chaque objet.
String operationId() {
  final random = Random.secure();
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replaceAllMapped(
    RegExp('[xy]'),
    (m) => (m[0] == 'y' ? 8 + random.nextInt(4) : random.nextInt(16))
        .toRadixString(16),
  );
}
