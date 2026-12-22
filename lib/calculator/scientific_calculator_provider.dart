import 'dart:math' as math;

import 'package:math_expressions/math_expressions.dart';
import 'package:smart_calculator/smart_calculator.dart';
import 'package:smart_calculator/src/models/calculator_provider.dart';

enum AngleMode { degrees, radians }

class ScientificCalculatorProvider extends CalculatorProvider {
  ScientificCalculatorProvider()
      : super(allowedModes: const [CalculatorMode.scientific]);

  AngleMode _angleMode = AngleMode.degrees;
  AngleMode get angleMode => _angleMode;

  void toggleAngleMode() {
    _angleMode =
        _angleMode == AngleMode.degrees ? AngleMode.radians : AngleMode.degrees;
    notifyListeners();
  }

  @override
  void buttonPressed(String buttonText) {
    if (buttonText != '=' || _angleMode == AngleMode.radians) {
      super.buttonPressed(buttonText);
      return;
    }

    String result;
    try {
      final expression = ShuntingYardParser().parse(output);
      result = _DegreeEvaluator().evaluate(expression).toString();
    } catch (_) {
      result = 'Error';
    }
    super.buttonPressed('C');
    super.buttonPressed(result);
  }
}

// Convert each function's evaluated argument, so compound arguments and
// nested trigonometric functions use the selected unit consistently.
class _DegreeEvaluator extends RealEvaluator {
  void _convertArgument() {
    final (degrees,) = pop1();
    push1(degrees * (math.pi / 180));
  }

  @override
  void visitSin(Sin func) {
    _convertArgument();
    super.visitSin(func);
  }

  @override
  void visitCos(Cos func) {
    _convertArgument();
    super.visitCos(func);
  }

  @override
  void visitTan(Tan func) {
    _convertArgument();
    super.visitTan(func);
  }
}
