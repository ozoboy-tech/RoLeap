import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/member_widgets.dart';
import '../../../shared/widgets/roleap_primary_button.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/goals_screen.dart';
import '../domain/offer.dart';
import 'offer_controller.dart';
import 'offer_widgets.dart';

// Cette clé identifie une tentative, jamais un compte ni une session.
// La base génère elle-même l'identifiant définitif de l'annonce.
String _requestId() {
  final random = Random.secure();
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replaceAllMapped(
    RegExp('[xy]'),
    (m) => (m[0] == 'y' ? 8 + random.nextInt(4) : random.nextInt(16))
        .toRadixString(16),
  );
}

class OfferEditor extends StatefulWidget {
  const OfferEditor(this.model, {super.key, this.initial});
  final OfferController model;
  final Offer? initial;
  @override
  State<OfferEditor> createState() => _OfferEditorState();
}

class _OfferEditorState extends State<OfferEditor> {
  final form = GlobalKey<FormState>();
  final request = _requestId();
  late final original = widget.initial;
  late Goal? category = original?.category;
  late DateTime? deadline = original?.deadline;
  late final fields = {
    'title': TextEditingController(text: original?.title),
    'organization_label': TextEditingController(text: original?.organization),
    'location': TextEditingController(text: original?.location),
    'source_note': TextEditingController(text: original?.source),
    'url_text': TextEditingController(text: original?.reference),
    'description': TextEditingController(text: original?.description),
  };
  bool saving = false, dirty = false;
  OfferFailure? error;

  @override
  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _back() async {
    if (saving) return;
    if (dirty) {
      final discard = await memberSheet<bool>(
        context,
        'Quitter la saisie ?',
        Builder(
          builder: (sheet) => Column(
            children: [
              const Text('Les modifications non enregistrées seront perdues.'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(sheet, false),
                child: const Text('Continuer la saisie'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(sheet, true),
                child: const Text('Quitter sans enregistrer'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || discard != true) return;
    }
    Navigator.pop(context);
  }

  void _edit() {
    if (!dirty || error != null) {
      setState(() {
        dirty = true;
        error = null;
      });
    }
  }

  Future<void> _chooseGoal() async {
    FocusScope.of(context).unfocus();
    final selected = await memberSheet<int>(
      context,
      'Catégorie',
      Builder(
        builder: (sheet) => Column(
          children: [
            MemberRow(
              Icons.remove_circle_outline,
              'Non précisée',
              selected: category == null,
              onTap: () => Navigator.pop(sheet, -1),
            ),
            for (final g in Goal.values)
              MemberRow(
                g.icon,
                g.label,
                selected: category == g,
                onTap: () => Navigator.pop(sheet, g.index),
              ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) {
      setState(() {
        category = selected == -1 ? null : Goal.values[selected];
        dirty = true;
      });
    }
  }

  Future<void> _chooseDate() async {
    FocusScope.of(context).unfocus();
    final now = widget.model.now;
    final today = DateTime(now.year, now.month, now.day);
    final keep =
        original != null && widget.model.favorite(original!.key) != null;
    final value = await showDatePicker(
      context: context,
      firstDate: keep ? DateTime(1900) : today,
      lastDate: DateTime(2200, 12, 31),
      initialDate:
          deadline == null ||
              (!keep &&
                  deadline!.isBefore(
                    DateTime.utc(now.year, now.month, now.day),
                  ))
          ? today
          : DateTime(deadline!.year, deadline!.month, deadline!.day),
      helpText: 'Date limite',
      cancelText: 'Annuler',
      confirmText: 'Choisir',
    );
    if (!mounted || value == null) return;
    setState(() {
      deadline = DateTime.utc(value.year, value.month, value.day);
      dirty = true;
    });
  }

  Future<void> _save() async {
    if (saving || widget.model.busy) return;
    FocusScope.of(context).unfocus();
    if (!form.currentState!.validate()) {
      await Scrollable.ensureVisible(form.currentContext!);
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final result = await widget.model.save({
        'id': original?.key.id,
        'version': original?.version ?? 0,
        'request_id': request,
        'category_code': category?.name,
        'deadline': deadline?.toIso8601String().split('T').first,
        for (final f in fields.entries)
          f.key: f.value.text.trim().isEmpty ? null : f.value.text.trim(),
      });
      if (mounted) Navigator.pop(context, result);
    } on OfferFailure catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = e;
        });
      }
    }
  }

  Widget _field(
    String key,
    String label,
    int limit,
    IconData icon, {
    bool lines = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        key: ValueKey(key),
        controller: fields[key],
        minLines: lines ? 3 : 1,
        maxLines: lines ? 7 : 1,
        keyboardType: lines ? TextInputType.multiline : TextInputType.text,
        textCapitalization: key == 'url_text'
            ? TextCapitalization.none
            : TextCapitalization.sentences,
        textInputAction: lines ? TextInputAction.newline : TextInputAction.next,
        enableSuggestions: false,
        autocorrect: false,
        onChanged: (_) => _edit(),
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: Icon(icon),
          errorMaxLines: 3,
        ),
        validator: (text) {
          final value = text?.trim() ?? '';
          if (key == 'title' && value.isEmpty) {
            return 'Indiquez le titre de l’offre.';
          }
          if (value.runes.length > limit) return 'Limite de $limit caractères.';
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope<Offer>(
    canPop: !dirty && !saving,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: MemberPage(
      header: OfferHeader(
        original == null ? 'Annonce privée' : 'Modifier mon annonce',
        back: _back,
      ),
      children: [
        const Text(
          'Seul le titre est obligatoire. Cette annonce reste privée et ne crée aucune candidature.',
        ),
        const SizedBox(height: 22),
        AbsorbPointer(
          absorbing: saving,
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _field('title', 'Titre de l’offre', 180, Icons.edit_outlined),
                _field(
                  'organization_label',
                  'Organisme',
                  160,
                  Icons.business_outlined,
                ),
                Panel(
                  child: MemberRow(
                    category?.icon ?? Icons.category_outlined,
                    'Catégorie',
                    subtitle: category?.label ?? 'Non précisée',
                    onTap: _chooseGoal,
                  ),
                ),
                const SizedBox(height: 16),
                _field('location', 'Lieu', 160, Icons.place_outlined),
                _field(
                  'source_note',
                  'Source ou référence',
                  400,
                  Icons.chat_bubble_outline,
                ),
                Panel(
                  child: MemberRow(
                    Icons.event_outlined,
                    'Date limite',
                    subtitle: deadline == null
                        ? 'Inconnue'
                        : dayLabel(deadline!),
                    onTap: _chooseDate,
                  ),
                ),
                if (deadline != null) ...[
                  TextButton(
                    onPressed: () => setState(() {
                      deadline = null;
                      dirty = true;
                    }),
                    child: const Text('Effacer la date'),
                  ),
                  const Text(
                    'Pour retrouver cette fiche après la clôture, ajoutez-la aux favoris avant la date limite.',
                  ),
                ],
                const SizedBox(height: 16),
                _field('url_text', 'Lien en texte libre', 2048, Icons.link),
                _field(
                  'description',
                  'Notes et consignes',
                  6000,
                  Icons.notes,
                  lines: true,
                ),
              ],
            ),
          ),
        ),
        if (error != null) InlineError(error!.message),
        if (saving)
          const Text('Enregistrement…', textAlign: TextAlign.center)
        else
          ListenableBuilder(
            listenable: widget.model,
            builder: (context, _) => widget.model.busy
                ? const Text('Chargement…')
                : RoLeapPrimaryButton(
                    label: original == null
                        ? 'Enregistrer pour moi'
                        : 'Enregistrer les modifications',
                    onPressed: _save,
                  ),
          ),
      ],
    ),
  );
}
