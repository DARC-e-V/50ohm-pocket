import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuenfzigohm/calculator/scientific_calculator_provider.dart';
import 'package:fuenfzigohm/screens/calculator_page.dart';

void main() {
  test('degrees handle trig functions, compound arguments and nested functions',
      () {
    final calculator = ScientificCalculatorProvider();
    addTearDown(calculator.dispose);
    expect(calculator.angleMode, AngleMode.degrees);
    final cases = {
      'sin(45)': math.sqrt(0.5),
      'cos(60)': 0.5,
      'tan(45)': 1.0,
      'sin(-30)': -0.5,
      'sin(180)': 0.0,
      'cos(90)': 0.0,
      'tan(180)': 0.0,
      'sin(30+15)': math.sqrt(0.5),
      '2*sin(45)^2': 1.0,
      'sin(cos(0)*90)': 1.0,
      'cos(sin(90)*60)': 0.5,
      'sqrt(9)+log(10,100)+2^3': 13.0,
    };
    for (final entry in cases.entries) {
      calculator.buttonPressed('C');
      calculator.buttonPressed(entry.key);
      calculator.buttonPressed('=');
      expect(double.parse(calculator.output), closeTo(entry.value, 1e-12),
          reason: entry.key);
    }
  });

  test('radians retain the original behavior and clearing retains the mode',
      () {
    final calculator = ScientificCalculatorProvider();
    addTearDown(calculator.dispose);
    calculator.toggleAngleMode();
    final cases = {
      'sin(45)': math.sin(45),
      'sin(${math.pi}/4)': math.sqrt(0.5),
      'cos(${math.pi}/3)': 0.5,
      'tan(${math.pi}/4)': 1.0,
      'sin(cos(0))': math.sin(1),
    };
    for (final entry in cases.entries) {
      calculator.buttonPressed('C');
      expect(calculator.angleMode, AngleMode.radians);
      calculator.buttonPressed(entry.key);
      calculator.buttonPressed('=');
      expect(double.parse(calculator.output), closeTo(entry.value, 1e-12),
          reason: entry.key);
    }
  });

  test('changing mode preserves input and errors can be cleared in either mode',
      () {
    final calculator = ScientificCalculatorProvider();
    addTearDown(calculator.dispose);
    calculator.buttonPressed('sin(45)');
    calculator.toggleAngleMode();
    expect(calculator.output, 'sin(45)');
    calculator.toggleAngleMode();
    expect(calculator.output, 'sin(45)');
    calculator.buttonPressed('=');
    expect(double.parse(calculator.output), closeTo(math.sqrt(0.5), 1e-12));
    calculator.buttonPressed('*2');
    calculator.buttonPressed('=');
    expect(double.parse(calculator.output), closeTo(math.sqrt(2), 1e-12));
    for (var i = 0; i < 2; i++) {
      calculator.buttonPressed('C');
      calculator.buttonPressed('sin(');
      calculator.buttonPressed('=');
      expect(calculator.output, 'Error');
      calculator.buttonPressed('C');
      calculator.buttonPressed('2+3');
      calculator.buttonPressed('=');
      expect(double.parse(calculator.output), 5);
      calculator.toggleAngleMode();
    }
  });

  testWidgets('angle switch is above the keypad and accessible in both modes',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: CalculatorPage()));
      final toggle = find.byKey(const ValueKey('calculator-angle-mode'));
      Finder button(String label) =>
          find.byKey(ValueKey('calculator-button-$label'));
      expect(find.text('DEG'), findsOneWidget);
      expect(tester.getBottomLeft(toggle).dy,
          lessThan(tester.getTopLeft(button('sin')).dy));

      for (final label in ['sin', '4', '5', ')']) {
        await tester.tap(button(label));
      }
      await tester.pump();
      expect(find.text('sin(45)'), findsOneWidget);
      for (final (mode, expected) in [
        ('Grad', 'RAD'),
        ('Bogenmaß', 'DEG'),
      ]) {
        final node = tester.getSemantics(find.bySemanticsLabel('Winkelmaß'));
        expect(node.getSemanticsData().value, mode);
        expect(
            node.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
        tester.binding.pipelineOwner.semanticsOwner!
            .performAction(node.id, ui.SemanticsAction.tap);
        await tester.pump();
        expect(find.text(expected), findsOneWidget);
        expect(find.text('sin(45)'), findsOneWidget);
      }
      await tester.tap(button('='));
      await tester.pump();
      expect(find.text(math.sin(math.pi / 4).toString()), findsOneWidget);

      // Both the title and switch remain usable on a small screen with large text.
      await tester.binding.setSurfaceSize(const Size(320, 568));
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const CalculatorPage(),
      ));
      await tester.pump();
      await tester.tap(toggle);
      await tester.pump();
      expect(find.text('RAD'), findsOneWidget);
      expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });
}
