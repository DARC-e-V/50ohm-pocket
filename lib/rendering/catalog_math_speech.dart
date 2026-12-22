import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_math_fork/src/ast/nodes/frac.dart';
import 'package:flutter_math_fork/src/ast/nodes/function.dart';
import 'package:flutter_math_fork/src/ast/nodes/multiscripts.dart';
import 'package:flutter_math_fork/src/ast/nodes/space.dart';
import 'package:flutter_math_fork/src/ast/nodes/sqrt.dart';
import 'package:flutter_math_fork/src/ast/nodes/style.dart';
import 'package:flutter_math_fork/src/ast/nodes/symbol.dart';
import 'package:flutter_math_fork/src/ast/syntax_tree.dart';
import 'package:flutter_math_fork/src/ast/types.dart';
import 'package:flutter_math_fork/src/parser/tex/parser.dart';

import 'catalog_latex.dart';
import 'catalog_markup.dart';
import 'catalog_quantity_speech.dart';

String? catalogMathTextSpeech(String input) =>
    catalogTextSpeech(input, catalogMathSpeech);

/// Read the catalog's mathematical structure without evaluating or correcting
/// it. Intentionally wrong quiz answers must retain exactly their meaning.
String? catalogMathSpeech(String input) {
  final quantity = catalogQuantitySpeech(input);
  if (quantity != null) return quantity;
  final expression = catalogMathWithSpokenQuantities(input, catalogMathSpeech);
  if (expression == null) return null;
  try {
    return _row(TexParser(expression, catalogMathSettings).parse().children)
        ?.text;
  } on ParseException {
    return null;
  }
}

class _Phrase {
  final String text;
  final bool atomic;
  const _Phrase(this.text, {this.atomic = true});

  String get grouped => atomic ? text : 'Klammer auf $text Klammer zu';
}

_Phrase? _row(List<GreenNode> children) {
  // \text and \symup become text-mode rows, not individual variables.
  final literal = _literal(children, textOnly: true);
  if (literal != null) return _Phrase(_textSpeech(literal));
  final reader = _MathReader(children);
  final phrase = reader.read();
  return reader.finished ? phrase : null;
}

class _MathReader {
  final List<GreenNode> nodes;
  int position = 0;

  _MathReader(List<GreenNode> children)
      : nodes = children.where((node) => node is! SpaceNode).toList();

  bool get finished => position == nodes.length;
  String? get symbol => finished ? null : _symbol(nodes[position]);

  _Phrase? read({String? until}) {
    final clauses = <String>[];
    final operands = <_Phrase>[];
    final operators = <String>[];
    var expectOperand = true;
    while (!finished && (expectOperand || symbol != until || until == null)) {
      if (!expectOperand && (symbol == ';' || symbol == ',')) {
        final separator = symbol == ';' ? ' Semikolon ' : ', ';
        position++;
        clauses.add(_join(operands, operators).text + separator);
        operands.clear();
        operators.clear();
        expectOperand = true;
      } else if (expectOperand) {
        final operand = _takeOperand();
        if (operand == null) return null;
        operands.add(operand);
        expectOperand = false;
      } else {
        final operator = _operators[symbol];
        if (operator != null) {
          position++;
          operators.add(operator);
        } else {
          // Juxtaposition is multiplication: 3π, jX or 2(R + I).
          // Unsupported punctuation is rejected by _takeOperand.
          operators.add('mal');
        }
        expectOperand = true;
      }
    }
    if (expectOperand || operands.isEmpty) return null;
    final last = _join(operands, operators);
    if (clauses.isEmpty) return last;
    return _Phrase('${clauses.join()}${last.text}', atomic: false);
  }

  _Phrase? _takeOperand() {
    if (finished) return null;
    final sign = switch (symbol) {
      '+' => 'plus',
      '-' || '−' => 'minus',
      '±' => 'plus minus',
      _ => _relations.contains(_operators[symbol]) ? _operators[symbol] : null,
    };
    if (sign != null) {
      position++;
      final operand = _takeOperand();
      return operand == null ? null : _Phrase('$sign ${operand.grouped}');
    }
    if (symbol == '(' || symbol == '|') {
      final absolute = symbol == '|';
      final close = absolute ? '|' : ')';
      position++;
      final body = read(until: close);
      if (body == null || symbol != close) return null;
      position++;
      return _Phrase(absolute
          ? 'Betrag von ${body.text} Ende des Betrags'
          : 'Klammer auf ${body.text} Klammer zu');
    }
    final node = nodes[position++];
    if (node is SymbolNode && RegExp(r'^\d$').hasMatch(node.symbol)) {
      final number = StringBuffer(node.symbol);
      while (!finished &&
          nodes[position] is SymbolNode &&
          RegExp(r'^[\d,.]$')
              .hasMatch((nodes[position] as SymbolNode).symbol)) {
        number.write((nodes[position++] as SymbolNode).symbol);
      }
      // TeX attaches a script to the last digit of 10^2. In spoken notation
      // those adjacent digits still form the numeric base 10, not 1 times 0^2.
      if (!finished && nodes[position] is MultiscriptsNode) {
        final scripted = nodes[position] as MultiscriptsNode;
        final lastDigits = _literal(scripted.base.children);
        if (lastDigits != null && RegExp(r'^\d+$').hasMatch(lastDigits)) {
          final base = catalogQuantitySpeech('$number$lastDigits');
          if (base == null) return null;
          position++;
          return _scripts(scripted, base: _Phrase(base));
        }
      }
      final speech = catalogQuantitySpeech(number.toString());
      return speech == null ? null : _Phrase(speech);
    }
    return _operand(node);
  }
}

_Phrase _join(List<_Phrase> operands, List<String> operators) {
  // Comparisons and separate equations need no outer parentheses. All compound
  // operands of arithmetic operations do, particularly nested fractions.
  final group = operators.any((operator) => !_relations.contains(operator));
  final words = <String>[];
  for (var index = 0; index < operands.length; index++) {
    if (index > 0) words.add(operators[index - 1]);
    words.add(group ? operands[index].grouped : operands[index].text);
  }
  return _Phrase(words.join(' '),
      atomic: operands.length == 1 && operands.single.atomic);
}

_Phrase? _operand(GreenNode node) {
  if (node is SymbolNode) {
    if (RegExp(r'^[a-zA-Z]$').hasMatch(node.symbol))
      return _Phrase(node.symbol);
    final name = _symbols[node.symbol];
    return name == null ? null : _Phrase(name);
  }
  if (node is EquationRowNode) return _row(node.children);
  if (node is StyleNode) {
    final literal = _literal(node.children);
    if (literal != null && RegExp(r'^[a-zA-Z]+$').hasMatch(literal)) {
      return _Phrase(_textSpeech(literal));
    }
    return _row(node.children);
  }
  if (node is FracNode) {
    final numerator = _row(node.numerator.children);
    final denominator = _row(node.denominator.children);
    if (numerator == null || denominator == null) return null;
    return _Phrase('${numerator.grouped} geteilt durch ${denominator.grouped}',
        atomic: false);
  }
  if (node is SqrtNode) {
    final base = _row(node.base.children);
    final index = node.index == null ? null : _row(node.index!.children);
    if (base == null || (node.index != null && index == null)) return null;
    final name = index == null ? 'Wurzel' : 'Wurzel mit Index ${index.grouped}';
    // Always close the root: sqrt(P)·R and sqrt(P·R) must sound different.
    return _Phrase('$name aus ${base.text} Ende der Wurzel');
  }
  if (node is MultiscriptsNode) {
    return _scripts(node);
  }
  if (node is FunctionNode) {
    final name = _literal(node.functionName.children);
    final function = {
      'tan': 'Tangens',
      'cos': 'Kosinus',
      'sin': 'Sinus',
      'log': 'Logarithmus',
      'ln': 'natürlicher Logarithmus'
    }[name];
    final argument = _row(node.argument.children);
    if (function == null || argument == null) return null;
    return _Phrase(
        '$function von ${argument.text} Ende des Funktionsarguments');
  }
  return null;
}

_Phrase? _scripts(MultiscriptsNode node, {_Phrase? base}) {
  if (node.presub != null || node.presup != null) return null;
  base ??= _row(node.base.children);
  final sub = node.sub == null ? null : _indexSpeech(node.sub!);
  final sup = node.sup == null ? null : _row(node.sup!.children);
  if (base == null ||
      (node.sub != null && sub == null) ||
      (node.sup != null && sup == null)) return null;
  return _Phrase('${base.grouped}'
      '${sub == null ? '' : ' Index $sub${sup == null ? '' : ' Ende des Index'}'}'
      '${sup == null ? '' : ' hoch ${sup.grouped}'}');
}

String? _indexSpeech(EquationRowNode index) {
  final literal = _literal(index.children);
  if (literal != null && RegExp(r'^[a-zA-Z0-9()]+$').hasMatch(literal)) {
    if (RegExp(r'^[A-Z]?[a-z]+$').hasMatch(literal)) return literal;
    final words = RegExp(r'[A-Z]+|[a-z]+|\d+|[()]')
        .allMatches(literal)
        .map((match) => _textSpeech(match[0]!));
    return words.join(' ');
  }
  return _row(index.children)?.grouped;
}

String? _symbol(GreenNode node) {
  if (node is SymbolNode) return node.symbol;
  // A comma followed by whitespace is a list separator. The renderer protects
  // it in its own row; decimal commas remain direct SymbolNodes.
  if (node is EquationRowNode && node.children.length == 1) {
    return _symbol(node.children.single);
  }
  return null;
}

String? _literal(List<GreenNode> nodes, {bool textOnly = false}) {
  if (nodes.isEmpty) return null;
  final result = StringBuffer();
  for (final node in nodes) {
    if (node is SymbolNode) {
      if (textOnly && node.mode != Mode.text) return null;
      result.write(node.symbol);
    } else if (node is EquationRowNode || node is StyleNode) {
      final children = node is EquationRowNode
          ? node.children
          : (node as StyleNode).children;
      final text = _literal(children, textOnly: textOnly);
      if (text == null) return null;
      result.write(text);
    } else {
      return null;
    }
  }
  return result.toString();
}

String _textSpeech(String text) => text
    .replaceAllMapped(
        RegExp(r'\b[A-Z]{2,}\b'), (match) => match[0]!.split('').join(' '))
    .replaceAll('(', ' Klammer auf ')
    .replaceAll(')', ' Klammer zu ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

const _relations = {
  'gleich',
  'ungleich',
  'größer als',
  'kleiner als',
  'größer oder gleich',
  'kleiner oder gleich',
  'viel kleiner als',
  'viel größer als',
  'ungefähr gleich'
};
const _operators = {
  '=': 'gleich',
  '≠': 'ungleich',
  '>': 'größer als',
  '<': 'kleiner als',
  '≥': 'größer oder gleich',
  '≤': 'kleiner oder gleich',
  '≪': 'viel kleiner als',
  '≫': 'viel größer als',
  '≈': 'ungefähr gleich',
  '+': 'plus',
  '-': 'minus',
  '−': 'minus',
  '±': 'plus minus',
  '⋅': 'mal',
  '·': 'mal',
  '×': 'mal',
  '/': 'geteilt durch',
  '÷': 'geteilt durch',
};
const _symbols = {
  'α': 'Alpha',
  'β': 'Beta',
  'γ': 'Gamma',
  'δ': 'Delta',
  'ε': 'Epsilon',
  'ζ': 'Zeta',
  'η': 'Eta',
  'θ': 'Theta',
  'ι': 'Iota',
  'κ': 'Kappa',
  'λ': 'Lambda',
  'μ': 'My',
  'ν': 'Ny',
  'ξ': 'Xi',
  'ο': 'Omikron',
  'π': 'Pi',
  'ρ': 'Rho',
  'σ': 'Sigma',
  'τ': 'Tau',
  'υ': 'Ypsilon',
  'φ': 'Phi',
  'ϕ': 'Phi',
  'χ': 'Chi',
  'ψ': 'Psi',
  'ω': 'Omega',
  'Γ': 'Gamma',
  'Δ': 'Delta',
  'Θ': 'Theta',
  'Λ': 'Lambda',
  'Ξ': 'Xi',
  'Π': 'Pi',
  'Σ': 'Sigma',
  'Φ': 'Phi',
  'Ψ': 'Psi',
  'Ω': 'Omega',
  '∞': 'unendlich',
  '…': 'und so weiter',
};
