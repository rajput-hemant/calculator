import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/history_entry.dart';
import '../provider/history_provider.dart';
import '../provider/pending_insert_provider.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../utils/math_parser.dart';
import '../utils/result_formatter.dart';
import '../utils/text_editing.dart';
import '../widgets/calc_display.dart';
import '../widgets/keypad.dart';
import '../widgets/main_appbar.dart';

// Keeps the expression readable when the keypad grows on tall screens.
const double _minDisplayHeight = 160;
const double _compactDisplayHeight = 112;
const double _minStackedBodyHeight = 280;
const double _wideWindowWidth = 600;

final RegExp _plainNumber = RegExp(r'^[\d.]+$');

class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({super.key});

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen> {
  final _expressionController = textEditingController();

  String _output = "";
  bool _showScientific = false;
  bool _degMode = true;
  bool _justEvaluated = false;

  /// Equations already evaluated this session, oldest first.
  final List<String> _tape = [];

  /// The stacked equation being edited in place, if any. The front expression
  /// waits in [_draft] meanwhile.
  int? _editing;
  ({String text, bool evaluated}) _draft = (text: '', evaluated: false);

  void _insertTextAtCaret(String text) {
    final cursorPosition = caretOffset(_expressionController);
    final updatedText =
        '${_expressionController.text.substring(0, cursorPosition)}$text${_expressionController.text.substring(cursorPosition)}';
    _expressionController.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: cursorPosition + text.length),
    );
    _edited();
  }

  // Edits a stacked equation in its slot; = writes it back there, without
  // touching history or growing the stack.
  void _recall(int index) {
    if (index == _editing) return;
    if (_editing == null) {
      _draft = (text: _expressionController.text, evaluated: _justEvaluated);
    }
    _editing = index;
    setTextKeepingCaret(_expressionController, _tape[index]);
    _edited();
  }

  void _finishEditing() {
    final index = _editing!;
    final expression = _expressionController.text;
    setState(() {
      if (expression.isNotEmpty && _output.isNotEmpty) {
        _tape[index] = expression;
      }
      _editing = null;
      setTextKeepingCaret(_expressionController, _draft.text);
    });
    _edited();
    if (_draft.evaluated) {
      setState(() {
        _output = '';
        _justEvaluated = true;
      });
    }
  }

  void _edited() {
    setState(() => _justEvaluated = false);
    _preview(_expressionController.text);
  }

  void _toggleDeg() {
    setState(() => _degMode = !_degMode);
    if (!_justEvaluated) _preview(_expressionController.text);
  }

  void _equals() {
    if (_editing != null) return _finishEditing();
    final expression = _expressionController.text;
    if (expression.isEmpty || _output.isEmpty) return;
    ref
        .read(historyProvider.notifier)
        .add(
          HistoryEntry(
            expression: expression,
            result: _output,
            timestamp: DateTime.now(),
          ),
        );
    _commitResult();
  }

  void _commitResult() {
    setState(() {
      _tape.add(_expressionController.text);
      setTextKeepingCaret(_expressionController, _output);
      _output = "";
      _justEvaluated = true;
    });
  }

  void _preview(String expression) {
    final result = _plainNumber.hasMatch(expression)
        ? null
        : MathParser.evaluate(expression, degrees: _degMode);
    setState(() => _output = result == null ? '' : formatResult(result));
  }

  @override
  void dispose() {
    _expressionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(pendingInsertProvider, (previous, next) {
      if ((next ?? '').isNotEmpty) {
        _insertTextAtCaret(next!);
        ref.read(pendingInsertProvider.notifier).setValue(null);
      }
    });

    return Scaffold(
      backgroundColor: Palette.of(context).bg,
      extendBodyBehindAppBar: true,
      appBar: MainAppBar(
        showScientific: _showScientific,
        onScientificToggle: () =>
            setState(() => _showScientific = !_showScientific),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: EdgeInsets.only(top: Tokens.topBarInset(context)),
          child: LayoutBuilder(
            builder: (context, box) {
              final horizontal = box.maxWidth > box.maxHeight;
              final compactStack =
                  !_showScientific &&
                  horizontal &&
                  box.maxWidth < _wideWindowWidth &&
                  box.maxHeight >= _minStackedBodyHeight;
              final display = CalcDisplay(
                controller: _expressionController,
                result: _output,
                tape: _tape,
                editing: _editing,
                onTapeTap: _recall,
                evaluated: _justEvaluated,
                compact: compactStack,
                angleUnit: _showScientific ? (_degMode ? 'DEG' : 'RAD') : null,
              );
              final keypad = Keypad(
                controller: _expressionController,
                isCalculator: true,
                compactRows: compactStack,
                showScientific: _showScientific,
                degMode: _degMode,
                justEvaluated: () => _justEvaluated,
                onDegToggle: _toggleDeg,
                onChanged: _edited,
                onPressed: _equals,
                onClear: () => setState(() {
                  _tape.clear();
                  _editing = null;
                }),
              );
              if (horizontal && !compactStack) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: display),
                    SizedBox(
                      width: box.maxWidth * (_showScientific ? 0.7 : 0.5),
                      child: keypad,
                    ),
                  ],
                );
              }
              final displayHeight = compactStack
                  ? _compactDisplayHeight
                  : _minDisplayHeight;
              return Column(
                children: [
                  Expanded(child: display),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: math.max(0, box.maxHeight - displayHeight),
                    ),
                    child: keypad,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
