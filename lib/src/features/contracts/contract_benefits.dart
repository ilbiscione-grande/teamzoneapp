import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';

/// Kontrakt (product owner, 2026-12-02): what a contract includes, picked
/// from suggestions or written by hand, and shown as a bulleted list.
List<String> contractBenefitSuggestions(String kind, bool sv) => switch (kind) {
  'player' =>
    sv
        ? const [
            'Fri utrustning',
            'Träningskläder',
            'Matchställ',
            'Fri medlems- och träningsavgift',
            'Gymkort',
            'Reseersättning',
            'Mat vid matcher',
            'Bostad',
            'Bil eller resor',
            'Försäkring',
          ]
        : const [
            'Free equipment',
            'Training wear',
            'Match kit',
            'Free membership and training fee',
            'Gym card',
            'Travel allowance',
            'Meals at matches',
            'Housing',
            'Car or travel',
            'Insurance',
          ],
  'leader' =>
    sv
        ? const [
            'Fri utrustning',
            'Ledarkläder',
            'Tränarutbildning',
            'Fri medlemsavgift',
            'Reseersättning',
            'Telefon',
            'Friskvårdsbidrag',
            'Mat vid matcher',
            'Försäkring',
          ]
        : const [
            'Free equipment',
            'Staff wear',
            'Coach education',
            'Free membership fee',
            'Travel allowance',
            'Phone',
            'Wellness allowance',
            'Meals at matches',
            'Insurance',
          ],
  _ =>
    sv
        ? const [
            'Fri utrustning',
            'Reseersättning',
            'Telefon',
            'Friskvårdsbidrag',
            'Försäkring',
          ]
        : const [
            'Free equipment',
            'Travel allowance',
            'Phone',
            'Wellness allowance',
            'Insurance',
          ],
};

/// The benefits as a bulleted list.
class ContractBenefitsList extends StatelessWidget {
  const ContractBenefitsList({super.key, required this.benefits});
  final List<String> benefits;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final benefit in benefits)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  '),
              Expanded(child: Text(benefit)),
            ],
          ),
        ),
    ],
  );
}

/// Picks the benefits: the chosen ones to remove, suggestions for the
/// contract's kind to add, and a field for one of the club's own.
class ContractBenefitsEditor extends StatefulWidget {
  const ContractBenefitsEditor({
    super.key,
    required this.benefits,
    required this.kind,
    required this.onChanged,
    this.enabled = true,
  });
  final List<String> benefits;

  /// player, leader or other: which suggestions to show.
  final String kind;
  final ValueChanged<List<String>> onChanged;
  final bool enabled;

  @override
  State<ContractBenefitsEditor> createState() => _ContractBenefitsEditorState();
}

class _ContractBenefitsEditorState extends State<ContractBenefitsEditor> {
  static const _max = 40;
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  bool _has(String label) =>
      widget.benefits.any((b) => b.toLowerCase() == label.trim().toLowerCase());

  void _add(String label) {
    final clean = label.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty || _has(clean) || widget.benefits.length >= _max) return;
    widget.onChanged([...widget.benefits, clean]);
  }

  void _addCustom() {
    _add(_custom.text);
    _custom.clear();
  }

  @override
  Widget build(BuildContext context) {
    final sv = AppStrings.of(context).isSwedish;
    final theme = Theme.of(context);
    final suggestions = contractBenefitSuggestions(
      widget.kind,
      sv,
    ).where((s) => !_has(s));
    final full = widget.benefits.length >= _max;
    return Column(
      key: const Key('contract-benefits'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(sv ? 'Förmåner' : 'Benefits', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        if (widget.benefits.isEmpty)
          Text(
            sv
                ? 'Inga förmåner än. Välj bland förslagen eller skriv en egen.'
                : 'No benefits yet. Pick a suggestion or write your own.',
            style: theme.textTheme.bodySmall,
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final benefit in widget.benefits)
                InputChip(
                  key: Key('benefit-$benefit'),
                  label: Text(benefit),
                  onDeleted: widget.enabled
                      ? () => widget.onChanged([
                          for (final b in widget.benefits)
                            if (b != benefit) b,
                        ])
                      : null,
                  deleteButtonTooltipMessage: sv ? 'Ta bort' : 'Remove',
                ),
            ],
          ),
        if (widget.enabled) ...[
          const SizedBox(height: 8),
          Text(
            sv ? 'Förslag' : 'Suggestions',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final suggestion in suggestions)
                ActionChip(
                  key: Key('benefit-suggestion-$suggestion'),
                  avatar: const Icon(Icons.add, size: 18),
                  label: Text(suggestion),
                  onPressed: full ? null : () => _add(suggestion),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('benefit-custom'),
                  controller: _custom,
                  enabled: !full,
                  maxLength: 200,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addCustom(),
                  decoration: InputDecoration(
                    labelText: sv ? 'Egen förmån' : 'Own benefit',
                    hintText: sv
                        ? 'T.ex. Hyrbil vid bortamatch'
                        : 'E.g. Car hire',
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                key: const Key('benefit-add'),
                tooltip: sv ? 'Lägg till' : 'Add',
                onPressed: full ? null : _addCustom,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
