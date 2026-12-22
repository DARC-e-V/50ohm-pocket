import 'package:flutter/material.dart';

import 'package:fuenfzigohm/catalog/catalog_edition.dart';

class CatalogSelection extends StatefulWidget {
  final CatalogEdition? initialEdition;
  final bool onboarding;
  final bool saving;
  final String? error;
  final ValueChanged<CatalogEdition> onSelected;
  final VoidCallback onBack;

  const CatalogSelection({
    super.key,
    this.initialEdition,
    this.onboarding = false,
    this.saving = false,
    this.error,
    required this.onSelected,
    required this.onBack,
  });

  @override
  State<CatalogSelection> createState() => _CatalogSelectionState();
}

class _CatalogSelectionState extends State<CatalogSelection> {
  CatalogEdition? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialEdition;
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                ExcludeSemantics(
                  child: Icon(Icons.event_outlined,
                      size: 64, color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(height: 24),
                Text(
                  widget.onboarding
                      ? 'Wann planst du deine Prüfung?'
                      : 'Welchen Fragenkatalog möchtest du nutzen?',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Bis einschließlich 31. März 2027 wird nach der 3. Auflage '
                  'geprüft. Ab dem 1. April 2027 gilt die 4. Auflage. '
                  'Wähle den Katalog passend zu deinem Prüfungstermin.',
                ),
                const SizedBox(height: 24),
                RadioGroup<CatalogEdition>(
                  groupValue: _selected,
                  onChanged: (value) {
                    if (!widget.saving) setState(() => _selected = value);
                  },
                  child: Column(children: [
                    for (final edition in CatalogEdition.values)
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: RadioListTile<CatalogEdition>(
                          key: ValueKey('catalog-${edition.number}'),
                          title: Text(edition.label),
                          subtitle:
                              Text('${edition.validity}\n${edition.published}'),
                          value: edition,
                          enabled: !widget.saving,
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Du kannst die Auswahl später jederzeit in den Einstellungen '
                  'ändern – auch zurück zur vorherigen Auflage. Dein Lernstand '
                  'für gemeinsame Fragen bleibt erhalten.',
                ),
                if (widget.error != null) ...[
                  const SizedBox(height: 16),
                  Semantics(
                      liveRegion: true,
                      child: Text(widget.error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error))),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: widget.saving || _selected == null
                      ? null
                      : () => widget.onSelected(_selected!),
                  child: widget.saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(widget.onboarding ? 'Weiter' : 'Übernehmen'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: widget.saving ? null : widget.onBack,
                  child: Text(widget.onboarding ? 'Zurück' : 'Abbrechen'),
                ),
              ],
            ),
          ),
        ),
      );
}
