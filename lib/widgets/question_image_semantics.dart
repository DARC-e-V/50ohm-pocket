import 'package:flutter/widgets.dart';

/// A separate screen-reader target for the official question illustration.
/// Suppress SVG/PNG internals so its description is announced exactly once.
class QuestionImageSemantics extends StatelessWidget {
  final String? description;
  final Widget child;

  const QuestionImageSemantics({
    super.key,
    required this.description,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        image: true,
        excludeSemantics: true,
        label: description?.trim().isNotEmpty == true
            ? description!.trim()
            : 'Abbildung zur Frage. Keine Bildbeschreibung verfügbar.',
        child: child,
      );
}

/// Keep an answer picture's description inside its radio button's semantics.
/// It must not create a second focus target separate from the answer control.
class AnswerImageSemantics extends StatelessWidget {
  final String? description;
  final String? prefix;
  final Widget child;

  const AnswerImageSemantics({
    super.key,
    required this.description,
    required this.child,
    this.prefix,
  });

  @override
  Widget build(BuildContext context) {
    final label = description?.trim().isNotEmpty == true
        ? description!.trim()
        : 'Antwortbild. Keine Bildbeschreibung verfügbar.';
    return Semantics(
      label: prefix == null ? label : '$prefix. $label',
      excludeSemantics: true,
      child: child,
    );
  }
}
