import 'package:flutter/material.dart';

import 'package:fuenfzigohm/constants.dart';

/// Keep all headings in the accessibility tree when a screen reader is active.
/// Otherwise retain lazy layout for the longer courses.
class AccessibleChapterList extends StatelessWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  const AccessibleChapterList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    if (!MediaQuery.accessibleNavigationOf(context)) {
      return ListView.builder(itemCount: itemCount, itemBuilder: itemBuilder);
    }
    return SingleChildScrollView(
      child: Column(
        // Match ListView's tight horizontal constraints in screen-reader mode.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(
          itemCount,
          (index) => Builder(builder: (context) => itemBuilder(context, index)),
        ),
      ),
    );
  }
}

/// A section heading, rather than a button with no action. Screen readers can
/// navigate to it through their heading controls and reveal it when focused.
class ChapterHeading extends StatelessWidget {
  final String title;
  final int questionCount;

  const ChapterHeading({
    super.key,
    required this.title,
    required this.questionCount,
  });

  @override
  Widget build(BuildContext context) {
    void reveal() => Scrollable.ensureVisible(context);

    return Semantics(
      container: true,
      header: true,
      headingLevel: 2,
      label: 'Kapitel: $title',
      value: '$questionCount ${questionCount == 1 ? 'Frage' : 'Fragen'}',
      onDidGainAccessibilityFocus: reveal,
      child: ExcludeSemantics(
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 100),
          decoration: BoxDecoration(
            color: main_col.withValues(alpha: 0.7),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(5),
              topRight: Radius.circular(5),
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(title,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center),
              if (questionCount > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$questionCount ${questionCount == 1 ? 'Frage' : 'Fragen'}',
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
