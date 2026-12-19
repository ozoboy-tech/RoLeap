part of 'offer_feed.dart';

const _gap = SizedBox(height: 14);

class _Choice<T> extends StatelessWidget {
  const _Choice(this.icon, this.title, this.value, this.choices, this.change);
  final IconData icon;
  final String title;
  final T value;
  final Map<T, String> choices;
  final ValueChanged<T> change;

  @override
  Widget build(BuildContext context) => MemberRow(
    icon,
    title,
    subtitle: choices[value],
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
                  selected: value == keys[i],
                  onTap: () => Navigator.pop(sheet, i),
                ),
            ],
          ),
        ),
      );
      if (context.mounted && i != null) change(keys[i]);
    },
  );
}

class _FilterPage extends StatefulWidget {
  const _FilterPage(this.initial, this.profile);
  final Criteria initial;
  final Profile profile;
  @override
  State<_FilterPage> createState() => _FilterPageState();
}

class _FilterPageState extends State<_FilterPage> {
  late Criteria f = widget.initial;
  late var amount = f.amount?.toString() ?? '';
  late var years = f.experience?.toString() ?? '';
  Widget field(
    String label,
    String value,
    ValueChanged<String> change, {
    int max = 120,
    bool number = false,
  }) => TextFormField(
    initialValue: value,
    maxLength: max,
    onChanged: change,
    keyboardType: number ? TextInputType.number : TextInputType.text,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      counterText: '',
    ),
  );

  @override
  Widget build(BuildContext context) {
    final validYears =
        years.isEmpty ||
        (RegExp(r'^[0-9]{1,2}$').hasMatch(years) && int.parse(years) <= 80);
    final validPay =
        !f.paid ||
        amount.isEmpty ||
        RegExp(r'^[1-9][0-9]{0,11}$').hasMatch(amount);
    return MemberPage(
      key: ObjectKey(f),
      header: const OfferHeader('Filtres'),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Heading('Recherche', small: true),
            TextButton(
              onPressed: () => setState(() {
                f = Criteria(personalized: f.personalized);
                amount = years = '';
              }),
              child: const Text('Réinitialiser'),
            ),
          ],
        ),
        _gap,
        field('Mot-clé', f.query, (v) => f.query = v),
        _gap,
        field('Métier', f.occupation, (v) => f.occupation = v),
        _gap,
        field('Ville ou pays', f.place, (v) => f.place = v),
        _gap,
        Panel(
          child: Column(
            children: [
              _Choice<bool>(
                Icons.public,
                'Périmètre et mobilité',
                f.personalized,
                {
                  true: 'Mon profil · ${widget.profile.area}',
                  false: 'Explorer sans restriction du profil',
                },
                (v) => setState(() => f.personalized = v),
              ),
              const Divider(height: 1, indent: 64),
              _Choice<Goal?>(Icons.category_outlined, 'Catégorie', f.category, {
                null: 'Toutes',
                for (final g in Goal.values) g: g.label,
              }, (v) => setState(() => f.category = v)),
              const Divider(height: 1, indent: 64),
              _Choice<Mode?>(Icons.laptop, 'Télétravail', f.mode, {
                null: 'Indifférent',
                for (final m in Mode.values) m: m.label,
              }, (v) => setState(() => f.mode = v)),
              const Divider(height: 1, indent: 64),
              _Choice<int?>(
                Icons.event_outlined,
                'Date de publication',
                f.days,
                const {
                  null: 'Toutes',
                  1: 'Aujourd’hui',
                  7: '7 derniers jours',
                  30: '30 derniers jours',
                },
                (v) => setState(() => f.days = v),
              ),
            ],
          ),
        ),
        if (f.personalized &&
            !widget.profile.exploring &&
            f.category != null &&
            !widget.profile.goals.contains(f.category)) ...[
          _gap,
          const Text(
            'Cette catégorie est hors de vos objectifs. Sélectionnez Explorer pour élargir la recherche.',
          ),
        ],
        _gap,
        field(
          'Années d’expérience disponibles',
          years,
          (v) => setState(() => years = v.trim()),
          number: true,
          max: 2,
        ),
        if (!validYears) const InlineError('Indiquez un nombre de 0 à 80.'),
        _gap,
        Panel(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Rémunération confirmée'),
                value: f.paid,
                onChanged: (v) => setState(() => f.paid = v),
              ),
              if (f.paid) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: field(
                    'Montant minimum facultatif',
                    amount,
                    (v) => setState(() => amount = v.trim()),
                    number: true,
                    max: 12,
                  ),
                ),
                if (!validPay)
                  const InlineError('Indiquez un montant entier positif.'),
                if (amount.isNotEmpty) ...[
                  _Choice<String>(
                    Icons.payments_outlined,
                    'Devise',
                    f.currency,
                    {
                      'XOF': 'FCFA (XOF)',
                      'XAF': 'FCFA (XAF)',
                      'EUR': 'Euro',
                      'USD': 'Dollar américain',
                      if (!['XOF', 'XAF', 'EUR', 'USD'].contains(f.currency))
                        f.currency: f.currency,
                    },
                    (v) => setState(() => f.currency = v),
                  ),
                  _Choice<PayPeriod>(Icons.timelapse, 'Unité', f.period, {
                    for (final p in PayPeriod.values) p: 'Par ${p.label}',
                  }, (v) => setState(() => f.period = v)),
                ],
              ],
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Inclure les offres à vérifier'),
                subtitle: const Text(
                  'Une information manquante reste signalée. Les critères incompatibles restent exclus.',
                ),
                value: f.mixed,
                onChanged: (v) => setState(() => f.mixed = v),
              ),
            ],
          ),
        ),
        _gap,
        FilledButton(
          onPressed: !validYears || !validPay
              ? null
              : () {
                  f.experience = int.tryParse(years);
                  f.amount = f.paid ? int.tryParse(amount) : null;
                  Navigator.pop(context, f.copy());
                },
          child: const Text(
            'Afficher les résultats',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class _SourcesStatus extends StatelessWidget {
  const _SourcesStatus(this.model);
  final OfferController model;

  @override
  Widget build(BuildContext context) {
    final h = model.library;
    final none = h?.enabled == 0;
    final title = none
        ? 'Aucune source activée'
        : h?.partial == true
        ? 'Résultats partiels'
        : model.searchError != null
        ? 'État des sources inconnu'
        : 'Sources indisponibles';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Panel(
        child: Column(
          children: [
            MemberRow(
              none ? Icons.public_outlined : Icons.cloud_off_outlined,
              title,
              subtitle:
                  model.searchError ??
                  (none
                      ? 'La collecte est désactivée. Vous pouvez saisir une annonce privée.'
                      : 'Les dernières offres connues restent consultables. Certaines sources n’ont pas pu être vérifiées.'),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: model.busy ? null : model.reload,
                  child: Text(none ? 'Actualiser le fil' : 'Réessayer'),
                ),
                if (none)
                  TextButton(
                    onPressed: () => addOffer(context, model),
                    child: const Text('Saisir une annonce privée'),
                  )
                else
                  TextButton(
                    onPressed: () =>
                        offerPage<void>(context, OfferLibrary(model)),
                    child: const Text('Voir mes favoris'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchSuggestions extends StatefulWidget {
  const _SearchSuggestions(this.model, this.initial);
  final OfferController model;
  final Criteria initial;
  @override
  State<_SearchSuggestions> createState() => _SearchSuggestionsState();
}

class _SearchSuggestionsState extends State<_SearchSuggestions> {
  late final f = widget.initial;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) => widget.model.revoked
        ? MemberPage(
            header: const OfferHeader('Rechercher'),
            children: [LibraryStatus(widget.model)],
          )
        : _suggestions(context),
  );

  Widget _suggestions(BuildContext context) {
    final recent = widget.model.recent;
    final term = normalize(f.query);
    final suggestions = widget.model.catalog
        .expand((o) => [o.occupation, o.title].nonNulls)
        .where((s) => s.runes.length <= 120 && normalize(s).contains(term))
        .toSet()
        .take(5);
    return MemberPage(
      header: const OfferHeader('Rechercher'),
      children: [
        TextFormField(
          autofocus: true,
          initialValue: f.query,
          maxLength: 120,
          decoration: const InputDecoration(
            labelText: 'Métier, mot-clé ou organisme',
            counterText: '',
          ),
          onChanged: (v) => setState(() => f.query = v),
          textInputAction: TextInputAction.search,
          onFieldSubmitted: (_) => Navigator.pop(context, f),
        ),
        if (term.isNotEmpty && suggestions.isNotEmpty) ...[
          _gap,
          const Heading('Suggestions', small: true),
          for (final s in suggestions)
            MemberRow(
              Icons.search,
              s,
              onTap: () => Navigator.pop(context, f..query = s),
            ),
        ],
        if (recent.isNotEmpty) ...[
          _gap,
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Heading('Recherches récentes', small: true),
              TextButton(
                onPressed: () => setState(recent.clear),
                child: const Text('Effacer'),
              ),
            ],
          ),
          for (final item in recent)
            MemberRow(
              Icons.history,
              item.summary,
              onTap: () => Navigator.pop(context, item.copy()),
            ),
        ],
        _gap,
        FilledButton(
          onPressed: () => Navigator.pop(context, f),
          child: const Text('Rechercher'),
        ),
      ],
    );
  }
}
