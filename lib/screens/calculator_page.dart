import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:provider/provider.dart';
import 'package:fuenfzigohm/calculator/scientific_calculator_provider.dart';

const _piInput = '3.141592653589793';
const _eInput = '2.718281828459045';

class CalculatorPage extends StatelessWidget {
  const CalculatorPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final darkMode = theme.brightness == Brightness.dark;
    final calculatorTheme = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        surface: darkMode ? const Color(0xFF263238) : const Color(0xFFE1E8ED),
        onSurface: darkMode ? Colors.white : const Color(0xFF172126),
      ),
    );

    return ChangeNotifierProvider(
      create: (_) => ScientificCalculatorProvider(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Taschenrechner'),
          actions: const [_AngleModeSwitch()],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Theme(
              data: calculatorTheme,
              child: const Column(
                children: [
                  Expanded(
                    flex: 2,
                    child: _CalculatorDisplay(),
                  ),
                  Expanded(
                    flex: 3,
                    child: _ScientificCalculatorKeypad(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AngleModeSwitch extends StatelessWidget {
  const _AngleModeSwitch();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ScientificCalculatorProvider>();
    final degrees = provider.angleMode == AngleMode.degrees;
    final hint = 'Zu ${degrees ? 'Bogenmaß' : 'Grad'} wechseln';
    return Tooltip(
      message: hint,
      excludeFromSemantics: true,
      child: TextButton(
        key: const ValueKey('calculator-angle-mode'),
        onPressed: provider.toggleAngleMode,
        child: Semantics(
          label: 'Winkelmaß',
          value: degrees ? 'Grad' : 'Bogenmaß',
          hint: hint,
          child: ExcludeSemantics(child: Text(degrees ? 'DEG' : 'RAD')),
        ),
      ),
    );
  }
}

class _CalculatorDisplay extends StatelessWidget {
  const _CalculatorDisplay();

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.bottomRight,
      padding: const EdgeInsets.all(16),
      child: Consumer<ScientificCalculatorProvider>(
        builder: (context, provider, _) => FittedBox(
          alignment: Alignment.centerRight,
          fit: BoxFit.scaleDown,
          child: Text(
            provider.output
                .replaceAll(_piInput, 'π')
                .replaceAll(_eInput, 'e')
                .replaceAll('log(10,', 'log₁₀('),
            style: const TextStyle(fontSize: 34),
          ),
        ),
      ),
    );
  }
}

class _ScientificCalculatorKeypad extends StatelessWidget {
  const _ScientificCalculatorKeypad();

  static const rows = [
    ['sin', 'cos', 'tan', 'sqrt', '⌫'],
    ['xʸ', 'π', 'log₁₀', 'e', 'x²'],
    ['7', '8', '9', '(', ')'],
    ['4', '5', '6', '+', '-'],
    ['1', '2', '3', '/', '*'],
    ['.', '0', 'C', '='],
  ];

  static void _backspace(ScientificCalculatorProvider provider) {
    final output = provider.output;
    var remaining = '';
    if (output != 'Error' && output != '0') {
      final token = [
        'log(10,',
        'sqrt(',
        'sin(',
        'cos(',
        'tan(',
        _piInput,
        _eInput,
      ].where(output.endsWith).firstOrNull;
      remaining = output.substring(0, output.length - (token?.length ?? 1));
    }
    provider.buttonPressed('C');
    if (remaining.isNotEmpty) provider.buttonPressed(remaining);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ScientificCalculatorProvider>();
    return Column(
      children: [
        for (final row in rows)
          Expanded(
            child: Row(
              children: [
                for (final button in row)
                  Expanded(
                    flex: button == '=' ? 2 : 1,
                    child: _CalculatorButton(
                      label: button,
                      onPressed: () {
                        if (button == '⌫') {
                          _backspace(provider);
                          return;
                        }
                        provider.buttonPressed(switch (button) {
                          'sin' => 'sin(',
                          'cos' => 'cos(',
                          'tan' => 'tan(',
                          'sqrt' => 'sqrt(',
                          'x²' => '^2',
                          'π' => _piInput,
                          'e' => _eInput,
                          'log₁₀' => 'log(10,',
                          'xʸ' => '^',
                          _ => button,
                        });
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CalculatorButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _CalculatorButton({
    required this.label,
    required this.onPressed,
  });

  String get _texLabel => switch (label) {
        'sin' => r'\sin(x)',
        'cos' => r'\cos(x)',
        'tan' => r'\tan(x)',
        'sqrt' => r'\sqrt{x}',
        'xʸ' => r'x^y',
        'x²' => r'x^2',
        'π' => r'\pi',
        'log₁₀' => r'\log_{10}(x)',
        '*' => r'\times',
        '/' => r'\div',
        'C' => r'\mathrm{C}',
        _ => label,
      };

  String get _semanticLabel => switch (label) {
        'sin' => 'Sinus',
        'cos' => 'Kosinus',
        'tan' => 'Tangens',
        'sqrt' => 'Quadratwurzel',
        'xʸ' => 'Potenz',
        'x²' => 'Quadrieren',
        '⌫' => 'Letzte Eingabe löschen',
        'π' => 'Pi',
        'log₁₀' => 'Zehnerlogarithmus',
        'e' => 'Eulersche Zahl',
        '*' => 'Mal',
        '/' => 'Geteilt',
        '-' => 'Minus',
        '+' => 'Plus',
        '=' => 'Ergebnis',
        'C' => 'Löschen',
        _ => label,
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isFunction = const {
      'sin',
      'cos',
      'tan',
      'sqrt',
      'xʸ',
      'x²',
      'π',
      'log₁₀',
      'e',
    }.contains(label);
    final isOperator = const {'/', '*', '-', '+', '(', ')'}.contains(label);

    final Color background;
    final Color foreground;
    if (label == '=') {
      background = colors.primary;
      foreground = colors.onPrimary;
    } else if (label == 'C' || label == '⌫') {
      background = colors.errorContainer;
      foreground = colors.onErrorContainer;
    } else if (isOperator) {
      background = colors.primaryContainer;
      foreground = colors.onPrimaryContainer;
    } else if (isFunction) {
      background = colors.secondaryContainer;
      foreground = colors.onSecondaryContainer;
    } else {
      background = colors.surface;
      foreground = colors.onSurface;
    }

    return Padding(
      padding: const EdgeInsets.all(4),
      child: SizedBox.expand(
        child: MaterialButton(
          key: ValueKey('calculator-button-$label'),
          onPressed: onPressed,
          color: background,
          textColor: foreground,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          child: Semantics(
            label: _semanticLabel,
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: label == '⌫'
                    ? Icon(Icons.backspace_outlined, color: foreground)
                    : Math.tex(
                        _texLabel,
                        key: ValueKey('calculator-label-$label'),
                        mathStyle: MathStyle.text,
                        textStyle: TextStyle(
                          color: foreground,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
