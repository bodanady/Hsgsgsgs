import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const CalculatorApp());
}

class CalculatorApp extends StatelessWidget {
  const CalculatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'آلة حاسبة',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0E1116),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF4F8CFF),
          secondary: Color(0xFFFF9F43),
          surface: Color(0xFF171C24),
        ),
        fontFamily: 'Roboto',
        useMaterial3: true,
      ),
      home: const CalculatorPage(),
    );
  }
}

// ---------------------------------------------------------------------------
// Expression parser (safe, no eval): numbers, + - × ÷ ^ % ! ( ),
// sin cos tan asin acos atan log ln √, constants π and e, implicit ×.
// ---------------------------------------------------------------------------
class ExpressionParser {
  final String input;
  final bool degrees;
  int _pos = 0;

  ExpressionParser(this.input, {required this.degrees});

  double parse() {
    final v = _expr();
    _skip();
    if (_pos != input.length) throw const FormatException('bad');
    return v;
  }

  void _skip() {
    while (_pos < input.length && input[_pos] == ' ') _pos++;
  }

  bool _eat(String s) {
    _skip();
    if (input.startsWith(s, _pos)) {
      _pos += s.length;
      return true;
    }
    return false;
  }

  double _expr() {
    var v = _term();
    while (true) {
      if (_eat('+')) {
        v += _term();
      } else if (_eat('-')) {
        v -= _term();
      } else {
        return v;
      }
    }
  }

  double _term() {
    var v = _factor();
    while (true) {
      if (_eat('×') || _eat('*')) {
        v *= _factor();
      } else if (_eat('÷') || _eat('/')) {
        v /= _factor();
      } else if (_startsPrimary()) {
        v *= _factor(); // implicit multiplication: 2π, 2(3), )(, 3sin(
      } else {
        return v;
      }
    }
  }

  bool _startsPrimary() {
    _skip();
    if (_pos >= input.length) return false;
    final c = input[_pos];
    return c == '(' ||
        c == 'π' ||
        c == '√' ||
        _isDigit(c) ||
        input.startsWith('sin', _pos) ||
        input.startsWith('cos', _pos) ||
        input.startsWith('tan', _pos) ||
        input.startsWith('log', _pos) ||
        input.startsWith('ln', _pos) ||
        (c == 'e' && !_isDigit(_peek(1)));
  }

  String _peek(int ahead) =>
      (_pos + ahead < input.length) ? input[_pos + ahead] : '';

  bool _isDigit(String c) => c.isNotEmpty && '0123456789.'.contains(c);

  double _factor() {
    var v = _unary();
    if (_eat('^')) {
      v = math.pow(v, _factor()).toDouble(); // right-associative
    }
    return v;
  }

  double _unary() {
    if (_eat('-')) return -_unary();
    if (_eat('+')) return _unary();
    return _postfix();
  }

  double _postfix() {
    var v = _primary();
    while (true) {
      if (_eat('%')) {
        v = v / 100;
      } else if (_eat('!')) {
        v = _factorial(v);
      } else {
        return v;
      }
    }
  }

  double _factorial(double v) {
    if (v < 0 || v != v.roundToDouble() || v > 170) {
      throw const FormatException('factorial');
    }
    var r = 1.0;
    for (var i = 2; i <= v; i++) {
      r *= i;
    }
    return r;
  }

  double _angle(double v) => degrees ? v * math.pi / 180 : v;
  double _unangle(double v) => degrees ? v * 180 / math.pi : v;

  double _primary() {
    _skip();
    if (_eat('(')) {
      final v = _expr();
      if (!_eat(')')) throw const FormatException('paren');
      return v;
    }
    if (_eat('π')) return math.pi;
    if (_eat('√')) return math.sqrt(_primary());
    for (final fn in ['asin', 'acos', 'atan', 'sin', 'cos', 'tan', 'log', 'ln']) {
      if (_eat(fn)) {
        final arg = _primary();
        switch (fn) {
          case 'sin':
            return math.sin(_angle(arg));
          case 'cos':
            return math.cos(_angle(arg));
          case 'tan':
            return math.tan(_angle(arg));
          case 'asin':
            return _unangle(math.asin(arg));
          case 'acos':
            return _unangle(math.acos(arg));
          case 'atan':
            return _unangle(math.atan(arg));
          case 'log':
            return math.log(arg) / math.ln10;
          case 'ln':
            return math.log(arg);
        }
      }
    }
    if (_pos < input.length &&
        input[_pos] == 'e' &&
        !_isDigit(_peek(1)) &&
        _peek(1) != '.') {
      _pos++;
      return math.e;
    }
    // number (supports scientific notation from previous results, e.g. 1.5e+21)
    final start = _pos;
    var seenDot = false;
    while (_pos < input.length) {
      final c = input[_pos];
      if ('0123456789'.contains(c)) {
        _pos++;
      } else if (c == '.' && !seenDot) {
        seenDot = true;
        _pos++;
      } else {
        break;
      }
    }
    if (start == _pos) throw const FormatException('number');
    // scientific notation
    if (_pos < input.length && input[_pos] == 'e') {
      var j = _pos + 1;
      if (j < input.length && (input[j] == '+' || input[j] == '-')) j++;
      if (j < input.length && '0123456789'.contains(input[j])) {
        _pos = j;
        while (_pos < input.length && '0123456789'.contains(input[_pos])) {
          _pos++;
        }
      }
    }
    return double.parse(input.substring(start, _pos));
  }
}

String formatResult(double v) {
  if (v.isNaN || v.isInfinite) return 'خطأ';
  if (v == 0) return '0';
  final abs = v.abs();
  if (abs >= 1e15 || abs < 1e-10) {
    var s = v.toStringAsExponential(10);
    s = s.replaceAll(RegExp(r'0+(?=e)'), '').replaceAll(RegExp(r'\.(?=e)'), '');
    return s;
  }
  if (v == v.roundToDouble()) return v.toInt().toString();
  var s = v.toStringAsFixed(10);
  s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  return s;
}

// ---------------------------------------------------------------------------
// UI
// ---------------------------------------------------------------------------
class HistoryItem {
  final String expr;
  final String result;
  const HistoryItem(this.expr, this.result);
}

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  String _expr = '';
  String _preview = '';
  bool _degrees = true;
  bool _scientific = false;
  bool _justEvaluated = false;
  final List<HistoryItem> _history = [];

  void _updatePreview() {
    if (_expr.trim().isEmpty) {
      _preview = '';
      return;
    }
    try {
      final v = ExpressionParser(_expr, degrees: _degrees).parse();
      _preview = formatResult(v);
    } catch (_) {
      _preview = '';
    }
  }

  void _press(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      switch (key) {
        case 'C':
          _expr = '';
          _justEvaluated = false;
          break;
        case '⌫':
          if (_expr.isNotEmpty) {
            // delete a whole function name at once when possible
            var cut = 1;
            for (final fn in ['asin(', 'acos(', 'atan(', 'sin(', 'cos(', 'tan(', 'log(', 'ln(']) {
              if (_expr.endsWith(fn)) {
                cut = fn.length;
                break;
              }
            }
            _expr = _expr.substring(0, _expr.length - cut);
          }
          _justEvaluated = false;
          break;
        case '=':
          if (_preview.isNotEmpty && _preview != 'خطأ') {
            _history.insert(0, HistoryItem(_expr, _preview));
            _expr = _preview;
            _justEvaluated = true;
          }
          break;
        case 'DEG':
          _degrees = !_degrees;
          break;
        case '+/-':
          if (_expr.isNotEmpty) {
            _expr = _expr.startsWith('-') ? _expr.substring(1) : '-$_expr';
          }
          break;
        default:
          const operators = ['+', '-', '×', '÷', '^'];
          if (_justEvaluated && !operators.contains(key) && key != '%' && key != '!') {
            _expr = ''; // start fresh after =
          }
          _justEvaluated = false;
          _expr += key;
      }
      _updatePreview();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('آلة حاسبة',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
          actions: [
            IconButton(
              icon: const Icon(Icons.history),
              tooltip: 'السجل',
              onPressed: _showHistory,
            ),
            IconButton(
              icon: Icon(_scientific ? Icons.calculate : Icons.functions),
              tooltip: _scientific ? 'عادية' : 'علمية',
              onPressed: () => setState(() => _scientific = !_scientific),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: _display()),
              AnimatedSize(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeInOutCubic,
                child: _scientific
                    ? _scientificPad()
                    : const SizedBox(width: double.infinity),
              ),
              _mainPad(),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _display() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Chip(
                key: ValueKey(_degrees),
                label: Text(_degrees ? 'DEG درجات' : 'RAD راديان',
                    style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
                backgroundColor: const Color(0xFF1E2632),
                side: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Text(
                _expr.isEmpty ? '0' : _expr,
                style: const TextStyle(
                    fontSize: 44, fontWeight: FontWeight.w600, height: 1.1),
                maxLines: 1,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Directionality(
            textDirection: TextDirection.ltr,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                          begin: const Offset(0, 0.3), end: Offset.zero)
                      .animate(anim),
                  child: child,
                ),
              ),
              child: Text(
                _preview.isEmpty ? ' ' : '= $_preview',
                key: ValueKey(_preview),
                textAlign: TextAlign.right,
                style: const TextStyle(
                    fontSize: 26, color: Color(0xFF8FA3BF), height: 1.1),
                maxLines: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scientificPad() {
    final rows = <List<String>>[
      ['DEG', 'sin(', 'cos(', 'tan(', 'π'],
      ['ln(', 'log(', '√', '^', 'e'],
      ['(', ')', '!', '%', '+/-'],
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          for (final row in rows)
            Row(
              children: [
                for (final k in row)
                  Expanded(
                    child: _CalcButton(
                      label: k == 'DEG' ? (_degrees ? 'DEG' : 'RAD') : k,
                      kind: _BtnKind.sci,
                      onTap: () => _press(k),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _mainPad() {
    final rows = <List<(String, _BtnKind)>>[
      [('C', _BtnKind.action), ('⌫', _BtnKind.action), ('%', _BtnKind.op), ('÷', _BtnKind.op)],
      [('7', _BtnKind.num), ('8', _BtnKind.num), ('9', _BtnKind.num), ('×', _BtnKind.op)],
      [('4', _BtnKind.num), ('5', _BtnKind.num), ('6', _BtnKind.num), ('-', _BtnKind.op)],
      [('1', _BtnKind.num), ('2', _BtnKind.num), ('3', _BtnKind.num), ('+', _BtnKind.op)],
      [('0', _BtnKind.num), ('.', _BtnKind.num), ('=', _BtnKind.equals)],
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          for (final row in rows)
            Row(
              children: [
                for (final (label, kind) in row)
                  Expanded(
                    flex: label == '=' ? 2 : 1,
                    child: _CalcButton(
                      label: label,
                      kind: kind,
                      onTap: () => _press(label),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  void _showHistory() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171C24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text('السجل',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    if (_history.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          setState(() => _history.clear());
                          Navigator.pop(ctx);
                        },
                        child: const Text('مسح الكل'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_history.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text('لسه مفيش عمليات',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF8FA3BF))),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _history.length,
                      itemBuilder: (_, i) {
                        final h = _history[i];
                        return ListTile(
                          title: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(h.expr,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                    color: Color(0xFF8FA3BF))),
                          ),
                          subtitle: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text('= ${h.result}',
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white)),
                          ),
                          onTap: () {
                            setState(() {
                              _expr = h.result;
                              _justEvaluated = true;
                              _updatePreview();
                            });
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

enum _BtnKind { num, op, action, equals, sci }

class _CalcButton extends StatefulWidget {
  final String label;
  final _BtnKind kind;
  final VoidCallback onTap;
  const _CalcButton(
      {required this.label, required this.kind, required this.onTap});

  @override
  State<_CalcButton> createState() => _CalcButtonState();
}

class _CalcButtonState extends State<_CalcButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (widget.kind) {
      _BtnKind.num => (const Color(0xFF1E2632), Colors.white),
      _BtnKind.op => (const Color(0xFF24344D), const Color(0xFF7FB0FF)),
      _BtnKind.action => (const Color(0xFF3A2430), const Color(0xFFFF7B93)),
      _BtnKind.equals => (const Color(0xFF4F8CFF), Colors.white),
      _BtnKind.sci => (const Color(0xFF141A22), const Color(0xFFB9C7DB)),
    };
    final isSci = widget.kind == _BtnKind.sci;
    return Padding(
      padding: const EdgeInsets.all(5),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: isSci ? 52 : 68,
            decoration: BoxDecoration(
              color: _down ? bg.withValues(alpha: 0.75) : bg,
              borderRadius: BorderRadius.circular(isSci ? 16 : 20),
            ),
            alignment: Alignment.center,
            child: Text(
              widget.label,
              style: TextStyle(
                fontSize: isSci ? 16 : 24,
                fontWeight:
                    widget.kind == _BtnKind.equals ? FontWeight.bold : FontWeight.w500,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
