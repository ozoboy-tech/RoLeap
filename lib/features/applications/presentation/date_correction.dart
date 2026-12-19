part of 'application_pages.dart';

/// Seule la date de la démarche ou de l'activité sélectionnée peut changer.
/// La version ouverte protège aussi contre une correction sur un autre appareil.
Future<void> correctDate(
  BuildContext context,
  OfferController offers,
  Dossier d, {
  String? eventId,
}) async {
  final model = offers.applications!;
  if (d.archived) {
    await openDossier(context, offers, d);
    return;
  }
  final activity = eventId == null
      ? null
      : d.activities
            .where((e) => e.id == eventId && e.kind == 'status')
            .firstOrNull;
  final steps = d.mandatory
      .where((p) => p.confirmed && p.confirmedDate?.length != 10)
      .toList();
  if (eventId != null && (activity == null || !d.canSelect(activity.after)) ||
      eventId == null && (!d.sent || steps.isEmpty)) {
    feedbackMessage(
      context,
      'Vérifiez le suivi dans le dossier avant de corriger cette date.',
    );
    return;
  }
  Procedure? step;
  if (eventId == null) {
    step = steps.length == 1
        ? steps.single
        : await memberSheet<Procedure>(
            context,
            'Quel dépôt préciser ?',
            Builder(
              builder: (sheet) => Column(
                children: [
                  for (final p in steps)
                    MemberRow(
                      Icons.description_outlined,
                      p.label,
                      subtitle: _date(p.confirmedDate),
                      onTap: () => Navigator.pop(sheet, p),
                    ),
                ],
              ),
            ),
          );
    if (step == null || !context.mounted) return;
  }
  await offerPage<void>(context, _CorrectDate(model, d, step, activity));
}

class _CorrectDate extends StatefulWidget {
  const _CorrectDate(this.model, this.d, this.step, this.event);
  final ApplicationController model;
  final Dossier d;
  final Procedure? step;
  final Activity? event;

  @override
  State<_CorrectDate> createState() => _CorrectDateState();
}

class _CorrectDateState extends State<_CorrectDate> {
  late final original = widget.step?.confirmedDate ?? widget.event?.date;
  late String? date = original;

  Future<void> save() async {
    final event = widget.event;
    final saved = await _save(
      context,
      widget.model,
      widget.d.command({
        'date': date,
        'declared': true,
        if (event == null) ...{
          'action': 'confirm',
          'child': widget.step!.id,
        } else ...{
          'action': 'status',
          'correction_of': event.id,
          'status': event.after.name,
          'source': event.source,
          'note': event.note,
          if (event.appointment != null)
            'appointment_at': event.appointment!.toIso8601String(),
          if (event.respondBy != null) 'respond_by': isoDay(event.respondBy!),
        },
      }),
    );
    if (mounted && saved != null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final event = widget.event;
    return _Editor(
      widget.model,
      'Date à préciser',
      [
        Panel(
          child: MemberRow(
            Icons.work_outline,
            d.title,
            subtitle: [d.organization, d.label].nonNulls.join(' · '),
          ),
        ),
        _space,
        Panel(
          child: MemberRow(
            Icons.event_outlined,
            widget.step?.label ?? event!.after.label,
            subtitle:
                '${_date(original)}. La saisie du ${dayLabel(event?.recorded ?? d.created)} ne remplace pas la date réelle.',
          ),
        ),
        _space,
        const Heading('Quelle précision avez-vous ?', small: true),
        _gap,
        _DateField(
          event == null
              ? 'Date du dépôt'
              : event.after.meeting
              ? 'Date de l’invitation'
              : 'Date du changement',
          date,
          (v) => setState(() => date = v),
          partial: true,
        ),
        _gap,
        const ReportNote(
          'Indiquez le jour, le mois ou seulement l’année. La période doit contenir toute l’estimation. Si la date reste inconnue, le total général conserve cette activité.',
        ),
      ],
      'Enregistrer la date',
      date == original ? null : save,
    );
  }
}
