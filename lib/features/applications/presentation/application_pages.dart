import 'package:material_ui/material_ui.dart';

import '../../../core/operation_id.dart';
import '../../../shared/widgets/member_widgets.dart';
import '../../opportunities/domain/offer.dart';
import '../../opportunities/presentation/offer_controller.dart';
import '../../opportunities/presentation/offer_detail.dart';
import '../../opportunities/presentation/offer_widgets.dart';
import '../../profile/domain/profile.dart';
import '../../statistics/presentation/statistics_widgets.dart';
import '../domain/application.dart';
import 'application_controller.dart';
import 'local_proof.dart';

part 'application_forms.dart';
part 'application_detail.dart';
part 'application_list.dart';
part 'application_entry.dart';
part 'date_correction.dart';

const _gap = SizedBox(height: 14);
const _space = SizedBox(height: 22);

String _obligations(int count) =>
    count == 1 ? 'une démarche obligatoire' : '$count démarches obligatoires';

String _date(String? date) {
  if (date == null) return 'Date inconnue';
  if (date.length == 4) return date;
  if (date.length == 7) {
    return dayLabel(DateTime.parse('$date-01')).substring(2);
  }
  return dayLabel(DateTime.parse(date));
}

Future<bool> _ask(
  BuildContext context,
  String title,
  String explanation,
  String button,
) async =>
    await memberSheet<bool>(
      context,
      title,
      Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(explanation),
            _space,
            FilledButton(
              onPressed: () => Navigator.pop(sheet, true),
              child: Text(button, textAlign: TextAlign.center),
            ),
            TextButton(
              onPressed: () => Navigator.pop(sheet, false),
              child: const Text('Annuler'),
            ),
          ],
        ),
      ),
    ) ==
    true;

Future<Dossier?> _save(
  BuildContext context,
  ApplicationController model,
  Fields fields, {
  String? operation,
}) async {
  try {
    return await model.change(fields, operation: operation);
  } on TrackingFailure catch (e) {
    if (context.mounted) feedbackMessage(context, e.message);
    return null;
  }
}

Future<void> openDossier(
  BuildContext context,
  OfferController offers,
  Dossier dossier,
) => offerPage<void>(context, _Detail(offers, dossier.id));

class _Service extends StatelessWidget {
  const _Service(this.model);
  final ApplicationController model;
  @override
  Widget build(BuildContext context) => model.error == TrackingFailure.session
      ? InlineError(TrackingFailure.session.message)
      : Panel(
          child: MemberRow(
            model.busy ? Icons.hourglass_top : Icons.refresh,
            model.busy
                ? 'Chargement des candidatures…'
                : 'Actualiser les candidatures',
            subtitle: model.busy ? null : model.error?.message,
            onTap: model.busy ? null : model.reload,
          ),
        );
}

class _Select<T> extends StatelessWidget {
  const _Select(
    this.title,
    this.icon,
    this.value,
    this.choices,
    this.onChange, {
    this.hint,
  });
  final String title;
  final IconData icon;
  final T value;
  final Map<T, String> choices;
  final ValueChanged<T> onChange;
  final String? hint;
  @override
  Widget build(BuildContext context) => Panel(
    child: MemberRow(
      icon,
      title,
      subtitle: hint ?? choices[value],
      trailing: Icons.expand_more,
      onTap: () async {
        FocusScope.of(context).unfocus();
        final keys = choices.keys.toList();
        final i = await memberSheet<int>(
          context,
          title,
          Builder(
            builder: (sheet) => Column(
              children: [
                for (var i = 0; i < keys.length; i++)
                  MemberRow(
                    icon,
                    choices[keys[i]]!,
                    selected: keys[i] == value,
                    onTap: () => Navigator.pop(sheet, i),
                  ),
              ],
            ),
          ),
        );
        if (context.mounted && i != null) onChange(keys[i]);
      },
    ),
  );
}

Widget _category(Goal? value, ValueChanged<Goal?> change) => _Select<Goal?>(
  'Catégorie',
  Icons.category_outlined,
  value,
  {null: 'Non précisée', for (final g in Goal.values) g: g.label},
  change,
);
Widget _channel(Channel channel, ValueChanged<Channel> change) => _Select(
  'Canal',
  Icons.alt_route,
  channel,
  {for (final c in Channel.values) c: c.label},
  change,
);

Widget _input(
  String label,
  int limit,
  ValueChanged<String> changed, {
  String? initial,
  int lines = 1,
  bool number = false,
  String? hint,
}) => TextFormField(
  initialValue: initial,
  onChanged: (v) => changed(v.trim()),
  maxLength: limit,
  minLines: lines,
  maxLines: lines == 1 ? 1 : 6,
  keyboardType: number
      ? TextInputType.number
      : lines == 1
      ? TextInputType.text
      : TextInputType.multiline,
  textCapitalization: TextCapitalization.sentences,
  decoration: InputDecoration(
    labelText: label,
    hintText: hint,
    counterText: '',
    border: const OutlineInputBorder(),
  ),
);

Future<DateTime?> _pickDate(
  BuildContext context,
  DateTime? date, {
  bool past = false,
}) async {
  FocusScope.of(context).unfocus();
  final now = DateTime.now().toUtc();
  final d = date ?? now;
  final result = await showDatePicker(
    context: context,
    initialDate: DateTime(d.year, d.month, d.day),
    firstDate: DateTime(1900),
    lastDate: past
        ? DateTime(now.year, now.month, now.day)
        : DateTime(2199, 12, 31),
    cancelText: 'Annuler',
    confirmText: 'Choisir',
  );
  return result == null
      ? null
      : DateTime.utc(result.year, result.month, result.day);
}

class _DateField extends StatelessWidget {
  const _DateField(this.title, this.value, this.change, {this.partial = false});
  final String title;
  final String? value;
  final ValueChanged<String?> change;
  final bool partial;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Panel(
        child: MemberRow(
          Icons.calendar_month_outlined,
          title,
          subtitle: _date(value),
          onTap: () async {
            final result = await _pickDate(
              context,
              value?.length == 10 ? DateTime.parse(value!) : null,
              past: partial,
            );
            if (context.mounted && result != null) change(isoDay(result));
          },
        ),
      ),
      if (partial || value != null)
        Wrap(
          alignment: WrapAlignment.end,
          children: [
            if (partial)
              TextButton(
                onPressed: () async {
                  final result = await memberSheet<String>(
                    context,
                    'Date approximative',
                    _Approximate(value),
                  );
                  if (context.mounted && result != null) change(result);
                },
                child: const Text('Mois ou année'),
              ),
            if (value != null)
              TextButton(
                onPressed: () => change(null),
                child: const Text('Effacer la date'),
              ),
          ],
        ),
    ],
  );
}

Future<String?> chooseMonthOrYear(
  BuildContext context, {
  String? value,
  DateTime? through,
}) => memberSheet<String>(
  context,
  'Mois ou année',
  _Approximate(value, through: through),
);

class _Approximate extends StatefulWidget {
  const _Approximate(this.value, {this.through});
  final String? value;
  final DateTime? through;
  @override
  State<_Approximate> createState() => _ApproximateState();
}

class _ApproximateState extends State<_Approximate> {
  late final now = widget.through ?? DateTime.now().toUtc();
  late String year = widget.value?.substring(0, 4) ?? '';
  late int month = (widget.value?.length ?? 0) >= 7
      ? int.parse(widget.value!.substring(5, 7))
      : 0;
  @override
  Widget build(BuildContext context) {
    final y = int.tryParse(year) ?? 0;
    final valid =
        year.length == 4 &&
        y >= 1900 &&
        (y < now.year || (y == now.year && month <= now.month));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _input(
          'Année',
          4,
          (s) => setState(() => year = s),
          initial: year,
          number: true,
        ),
        _gap,
        _Select('Mois', Icons.date_range, month, {
          0: widget.through == null ? 'Mois inconnu' : 'Toute l’année',
          for (int m = 1; m <= 12; m++)
            m: dayLabel(DateTime(2020, m, 1)).split(' ')[1],
        }, (v) => setState(() => month = v)),
        _gap,
        FilledButton(
          onPressed: valid
              ? () => Navigator.pop(
                  context,
                  month == 0
                      ? year
                      : '$year-${month.toString().padLeft(2, '0')}',
                )
              : null,
          child: const Text('Choisir'),
        ),
      ],
    );
  }
}

class _Editor extends StatelessWidget {
  const _Editor(this.model, this.title, this.fields, this.button, this.save);
  final ApplicationController model;
  final String title, button;
  final List<Widget> fields;
  final Future<void> Function()? save;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) => PopScope(
      canPop: !model.busy,
      child: MemberPage(
        header: OfferHeader(title),
        children: [
          AbsorbPointer(
            absorbing: model.busy,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: fields,
            ),
          ),
          _space,
          if (model.error != null)
            _Service(model)
          else
            FilledButton(
              onPressed: model.busy ? null : save,
              child: Text(
                model.busy ? 'Enregistrement…' : button,
                textAlign: TextAlign.center,
              ),
            ),
          TextButton(
            onPressed: model.busy ? null : () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
        ],
      ),
    ),
  );
}
