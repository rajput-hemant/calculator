import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../provider/preferences_provider.dart';
import '../theme/app_icons.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../utils/text_editing.dart';
import 'press_morph.dart';

// Inserting one of these after a result continues the calculation; anything
// else starts a fresh expression.
const _continuations = {'+', '-', 'x', '/', '%', '^', '²', '±'};

final _binaryOperators = RegExp(r'^[+\-x/^]$');
final _trailingOperators = RegExp(r'[+\-x/^]+$');
final _signable = RegExp(r'[x/^]$');
final _notNumber = RegExp(r'[^\d.]');

class Keypad extends ConsumerStatefulWidget {
  const Keypad({
    super.key,
    required this.controller,
    required this.onChanged,
    this.onPressed,
    this.isCalculator = false,
    this.compactRows = false,
    this.showScientific = false,
    this.degMode = true,
    this.justEvaluated,
    this.onDegToggle,
    this.onClear,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback? onPressed;
  final bool isCalculator;
  final bool compactRows;
  final bool showScientific;
  final bool degMode;

  /// Asked at press time: true while the expression is a result from `=`, so
  /// a digit or function starts over.
  final bool Function()? justEvaluated;
  final VoidCallback? onDegToggle;

  /// C (clear) was pressed; the expression is already cleared.
  final VoidCallback? onClear;

  @override
  ConsumerState<Keypad> createState() => _KeypadState();
}

class _KeypadState extends ConsumerState<Keypad> {
  static const double _sidePadding = 24;
  static const double _bottomPadding = 12;
  static const double _basicGap = 14;
  static const double _compactGap = 12;
  static const double _compactKeyHeight = 60;
  static const double _stripKeyHeight = 48;
  static const double _stripGap = 8;
  static const double _bandGap = 16;
  static const double _maxKeyWidth = 88;

  bool get _justEvaluated => widget.justEvaluated?.call() ?? false;

  // Medium is the keyboard tap. On Samsung, light, heavy and selection
  // haptics are 1 ms pulses, too short to feel.
  void _haptic() {
    if (ref.read(preferencesProvider).hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
  }

  void insertText(String text) {
    _haptic();
    final fresh = _justEvaluated && !_continuations.contains(text);
    final current = fresh ? '' : widget.controller.text;
    final cursor = fresh ? 0 : caretOffset(widget.controller);
    final after = current.substring(cursor);
    var before = current.substring(0, cursor);
    if (_binaryOperators.hasMatch(text)) {
      // An operator typed after another replaces it. A minus may follow x / ^
      // as a sign.
      if (text != '-' || !_signable.hasMatch(before)) {
        before = before.replaceFirst(_trailingOperators, '');
      }
    }
    widget.controller.value = TextEditingValue(
      text: '$before$text$after',
      selection: TextSelection.collapsed(offset: before.length + text.length),
    );
    widget.onChanged();
  }

  void _backspace() {
    _haptic();
    final cursor = caretOffset(widget.controller);
    final deleteFrom = cursor > 0 ? cursor - 1 : 0;
    widget.controller.value = TextEditingValue(
      text: widget.controller.text.replaceRange(deleteFrom, cursor, ''),
      selection: TextSelection.collapsed(offset: deleteFrom),
    );
    widget.onChanged();
  }

  /// Closes an open parenthesis once an operand has been typed, else opens one.
  String _parenAction() {
    final text = widget.controller.text;
    final open = '('.allMatches(text).length - ')'.allMatches(text).length;
    final afterOperand = RegExp(r'[\d.)!%πe²]$').hasMatch(text);
    return open > 0 && afterOperand ? ')' : '(';
  }

  void _smartDot() {
    final text = widget.controller.text;
    final lastOperatorIndex = text.lastIndexOf(_notNumber);
    final lastDotIndex = text.lastIndexOf('.');
    if (!_justEvaluated && lastDotIndex > lastOperatorIndex) return;
    insertText('.');
  }

  void _clear() {
    setTextKeepingCaret(widget.controller, '');
    widget.onChanged();
    widget.onClear?.call();
    _haptic();
  }

  void _equals() {
    widget.onPressed?.call();
    _haptic();
  }

  void _toggleDeg() {
    widget.onDegToggle?.call();
    _haptic();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final (:buttonShape, :buttonElevation) = ref.watch(
      preferencesProvider.select(
        (s) => (buttonShape: s.buttonShape, buttonElevation: s.buttonElevation),
      ),
    );
    final scientific = widget.isCalculator && widget.showScientific;
    final numeral = widget.isCalculator && !scientific
        ? Numerals.key
        : Numerals.keyCompact;
    final opGlyph = Numerals.key.copyWith(fontWeight: FontWeight.w300);
    final bigOpGlyph = opGlyph.copyWith(fontSize: 36);
    final stripLabel = Numerals.keyCompact.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w500,
    );

    final shadows = buttonElevation == ButtonElevation.raised
        ? [
            BoxShadow(
              color: p.keyShadow,
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ]
        : const <BoxShadow>[];

    Widget cell(
      String label,
      Widget content,
      VoidCallback onTap, {
      Color? color,
      Color? pressColor,
      ButtonShape? shape,
    }) {
      return PressMorph(
        label: label,
        onTap: onTap,
        color: color ?? p.key,
        pressColor: pressColor ?? p.keyPress,
        shape: shape ?? buttonShape,
        shadows: shadows,
        child: Center(
          child: FittedBox(fit: BoxFit.scaleDown, child: content),
        ),
      );
    }

    Widget digit(String d) => cell(
      d,
      Text(d, style: numeral.copyWith(color: p.label)),
      () => insertText(d),
    );

    Widget symbol(
      String label,
      String spoken,
      VoidCallback onTap, {
      Color? textColor,
    }) => cell(
      spoken,
      Text(
        label,
        style: numeral.copyWith(
          color: textColor ?? p.label,
          fontSize: numeral.fontSize! * 0.8,
        ),
      ),
      onTap,
      color: p.keyFn,
    );

    Widget op(String glyph, String spoken, String text, TextStyle style) =>
        cell(
          spoken,
          Text(glyph, style: style.copyWith(color: p.accent)),
          () => insertText(text),
          color: p.keyFn,
        );

    Widget ac() => cell(
      'Clear',
      Text('C', style: numeral.copyWith(color: p.danger)),
      _clear,
      color: p.keyFn,
    );

    Widget backspace() => cell(
      'Delete',
      Icon(AppIcons.backspace, size: numeral.fontSize, color: p.danger),
      _backspace,
      color: p.keyFn,
    );

    Widget equals() => cell(
      'Equals',
      Text('=', style: numeral.copyWith(color: p.onAccent)),
      _equals,
      color: p.accent,
      pressColor: p.accentPress,
    );

    Widget fn(String label, String spoken, String text) => cell(
      spoken,
      Text(label, style: stripLabel.copyWith(color: p.accent)),
      () => insertText(text),
      color: p.fill,
      shape: ButtonShape.round,
    );

    Widget degKey() => cell(
      widget.degMode ? 'Degrees' : 'Radians',
      Text(
        widget.degMode ? 'DEG' : 'RAD',
        style: stripLabel.copyWith(color: p.accent),
      ),
      _toggleDeg,
      color: p.accentSoft,
      shape: ButtonShape.round,
    );

    final dot = widget.isCalculator ? _smartDot : () => insertText('.');
    final keypad = [
      [
        ac(),
        backspace(),
        scientific
            ? symbol(
                'x!',
                'Factorial',
                () => insertText('!'),
                textColor: p.accent,
              )
            : symbol(
                '%',
                'Percent',
                () => insertText('%'),
                textColor: p.accent,
              ),
        op('÷', 'Divide', '/', bigOpGlyph),
      ],
      [
        digit('7'),
        digit('8'),
        digit('9'),
        op('×', 'Multiply', 'x', bigOpGlyph),
      ],
      [digit('4'), digit('5'), digit('6'), op('−', 'Minus', '-', opGlyph)],
      [digit('1'), digit('2'), digit('3'), op('+', 'Plus', '+', opGlyph)],
      [
        symbol('()', 'Parentheses', () => insertText(_parenAction())),
        digit('0'),
        cell('Point', Text('.', style: numeral.copyWith(color: p.label)), dot),
        widget.isCalculator ? equals() : backspace(),
      ],
    ];

    final strip = [
      [
        fn('sin', 'sine', 'sin('),
        fn('cos', 'cosine', 'cos('),
        fn('tan', 'tangent', 'tan('),
        fn('ln', 'natural log', 'ln('),
        fn('log', 'log', 'log('),
      ],
      [
        fn('sin⁻¹', 'arcsine', 'sin⁻¹('),
        fn('cos⁻¹', 'arccosine', 'cos⁻¹('),
        fn('tan⁻¹', 'arctangent', 'tan⁻¹('),
        fn('√', 'Square root', '√'),
        fn('x²', 'Squared', '²'),
      ],
      [
        fn('xʸ', 'Power', '^'),
        fn('π', 'Pi', 'π'),
        fn('e', "Euler's number", 'e'),
        fn('%', 'Percent', '%'),
        degKey(),
      ],
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _sidePadding,
          0,
          _sidePadding,
          _bottomPadding,
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final height = box.maxHeight;
            final wide = box.maxWidth > height;
            // Caps key size so tablets get a centred pad, not huge keys.
            final cap =
                _maxKeyWidth * (scientific && wide ? 9 : 4) +
                _basicGap * (scientific && wide ? 8 : 3);
            final width = math.min(box.maxWidth, cap);
            final gap = scientific || !widget.isCalculator
                ? _compactGap
                : _basicGap;
            final rowGap = math.min(
              widget.compactRows ? _stripGap : gap,
              height / 16,
            );
            final bandGap = math.min(_bandGap, width / 4);
            final Widget pad;
            if (scientific && wide) {
              final keyHeight = math.min(
                _compactKeyHeight,
                (height - 4 * rowGap) / 5,
              );
              pad = Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: _rows(strip, keyHeight, rowGap, gap),
                  ),
                  SizedBox(width: bandGap),
                  Expanded(
                    flex: 4,
                    child: _rows(keypad, keyHeight, rowGap, gap),
                  ),
                ],
              );
            } else if (scientific) {
              const naturalHeight =
                  3 * _stripKeyHeight +
                  2 * _stripGap +
                  _bandGap +
                  5 * _compactKeyHeight +
                  4 * _compactGap;
              final scale = math.min(1.0, height / naturalHeight);
              pad = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _rows(
                    strip,
                    _stripKeyHeight * scale,
                    _stripGap * scale,
                    _stripGap,
                  ),
                  SizedBox(height: _bandGap * scale),
                  _rows(
                    keypad,
                    _compactKeyHeight * scale,
                    _compactGap * scale,
                    gap,
                  ),
                ],
              );
            } else {
              final cellWidth = (width - 3 * _columnGap(width, 4, gap)) / 4;
              final keyHeight = math.min(
                widget.isCalculator ? cellWidth : _compactKeyHeight,
                (height - 4 * rowGap) / 5,
              );
              pad = _rows(keypad, keyHeight, rowGap, gap);
            }
            // Natural height, not the full box: the calculator display takes the rest.
            return Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1,
              child: RepaintBoundary(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: cap),
                  child: pad,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  double _columnGap(double width, int columns, double gap) =>
      math.min(gap, width / (4 * (columns - 1)));

  Widget _rows(
    List<List<Widget>> rows,
    double keyHeight,
    double rowGap,
    double columnGap,
  ) {
    return LayoutBuilder(
      builder: (context, box) {
        final gap = _columnGap(box.maxWidth, rows.first.length, columnGap);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, row) in rows.indexed) ...[
              if (index > 0) SizedBox(height: rowGap),
              SizedBox(
                height: keyHeight,
                child: Row(
                  children: [
                    for (final (column, key) in row.indexed) ...[
                      if (column > 0) SizedBox(width: gap),
                      Expanded(child: key),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
