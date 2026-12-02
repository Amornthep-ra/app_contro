import 'package:flutter/material.dart';

import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import 'clean_widgets.dart';

/// Words of the layout name dialog, shared with tests.
abstract final class LayoutNameText {
  static const title = 'Name this layout';
  static const hint = 'For example: Race day';
  static const helper = 'Letters, numbers and spaces.';
  static const cancel = 'Cancel';
  static const save = 'Save';
}

/// Longest name a layout can have.
const int layoutNameMaxLength = 24;

/// Asks for the name of a saved layout. Returns the trimmed name, or null
/// for Cancel or Back. [validator] gives the error text for a name, or
/// null when it is fine; nothing red shows before the user types. [title]
/// and [hint] default to the layout wording.
Future<String?> showLayoutNameDialog({
  required BuildContext context,
  required String? Function(String value) validator,
  String? currentName,
  String title = LayoutNameText.title,
  String hint = LayoutNameText.hint,
}) {
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: false,
    barrierLabel: LayoutNameText.cancel,
    barrierColor: CleanPalette.ink.withValues(alpha: 0.32),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (_, __, ___) => Material(
      type: MaterialType.transparency,
      child: _LayoutNameDialog(
        currentName: currentName,
        validator: validator,
        title: title,
        hint: hint,
      ),
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _LayoutNameDialog extends StatefulWidget {
  const _LayoutNameDialog({
    required this.currentName,
    required this.validator,
    required this.title,
    required this.hint,
  });

  final String? currentName;
  final String title;
  final String hint;
  final String? Function(String value) validator;

  @override
  State<_LayoutNameDialog> createState() => _LayoutNameDialogState();
}

class _LayoutNameDialogState extends State<_LayoutNameDialog> {
  /// Below this much height (screen minus keyboard and safe areas), e.g. a
  /// phone held sideways with the keyboard up, the dialog becomes one row
  /// (name, Cancel, Save) above the keyboard.
  static const double compactBelowHeight = 230;

  late final TextEditingController _controller;

  // The field moves between the two layouts when the keyboard opens. A
  // GlobalKey and an owned FocusNode keep its state, so it stays focused and
  // the keyboard stays up instead of closing and flipping the layout back.
  final _fieldKey = GlobalKey();
  late final FocusNode _focusNode;

  /// Errors show once the user has typed or pressed Save.
  bool _showError = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentName ?? '');
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String? get _error =>
      _showError ? widget.validator(_controller.text.trim()) : null;

  bool get _canSave => !_closing && _controller.text.trim().isNotEmpty;

  void _submit() {
    if (!_canSave) return;
    final value = _controller.text.trim();
    if (widget.validator(value) != null) {
      setState(() => _showError = true);
      return;
    }
    setState(() => _closing = true);
    FocusManager.instance.primaryFocus?.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(value);
      } else {
        setState(() => _closing = false);
      }
    });
  }

  void _cancel() {
    if (_closing) return;
    Navigator.of(context).pop();
  }

  Widget _buildField({required bool compact}) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(CleanRadius.md),
          borderSide: BorderSide(color: color, width: width),
        );
    return TextField(
      key: _fieldKey,
      controller: _controller,
      focusNode: _focusNode,
      autofocus: true,
      maxLength: layoutNameMaxLength,
      textInputAction: TextInputAction.done,
      style: CleanText.headline,
      cursorColor: CleanPalette.ink,
      decoration: InputDecoration(
        // One row has no title above the field, so the field says it.
        hintText: compact ? widget.title : widget.hint,
        hintStyle: CleanText.headline.copyWith(
          color: CleanPalette.inkMuted,
          fontWeight: FontWeight.w400,
        ),
        helperText: compact ? null : LayoutNameText.helper,
        helperStyle: CleanText.bodySmall,
        errorText: _error,
        errorStyle: CleanText.bodySmall.copyWith(color: CleanPalette.danger),
        errorMaxLines: compact ? 1 : 2,
        // The 0/24 counter would add a line the one row has no room for.
        counterText: compact ? '' : null,
        counterStyle: CleanText.bodySmall,
        isDense: compact,
        filled: true,
        fillColor: CleanPalette.surface,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: compact ? 13 : 14,
        ),
        border: border(CleanPalette.border),
        enabledBorder: border(CleanPalette.border),
        focusedBorder: border(CleanPalette.ink, 1.5),
        errorBorder: border(CleanPalette.danger),
        focusedErrorBorder: border(CleanPalette.danger, 1.5),
      ),
      onChanged: (_) {
        if (_closing) return;
        setState(() => _showError = true);
      },
      onSubmitted: (_) => _submit(),
    );
  }

  Widget _buildButtons() {
    return Row(
      children: [
        Expanded(
          child: CleanSecondaryButton(
            label: LayoutNameText.cancel,
            height: CleanSpace.minTap,
            onPressed: _closing ? null : _cancel,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: CleanPrimaryButton(
            label: LayoutNameText.save,
            height: CleanSpace.minTap,
            onPressed: _canSave ? _submit : null,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.viewInsetsOf(context);
    // The dialog sits above the keyboard: showGeneralDialog has no
    // Scaffold to take the keyboard out of its box.
    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: insets.bottom),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxHeight < compactBelowHeight
              ? _buildCompact()
              : _buildFull(),
        ),
      ),
    );
  }

  static final _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(CleanRadius.xl),
  );

  Widget _buildCompact() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(CleanSpace.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Material(
            color: CleanPalette.surface,
            shape: _shape,
            child: Padding(
              padding: const EdgeInsets.all(CleanSpace.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildField(compact: true)),
                  const SizedBox(width: CleanSpace.sm),
                  CleanSecondaryButton(
                    label: LayoutNameText.cancel,
                    height: CleanSpace.minTap,
                    onPressed: _closing ? null : _cancel,
                  ),
                  const SizedBox(width: CleanSpace.sm),
                  CleanPrimaryButton(
                    label: LayoutNameText.save,
                    height: CleanSpace.minTap,
                    onPressed: _canSave ? _submit : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFull() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(CleanSpace.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Material(
            color: CleanPalette.surface,
            shape: _shape,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(widget.title, style: CleanText.title),
                    const SizedBox(height: 14),
                    _buildField(compact: false),
                    const SizedBox(height: CleanSpace.md),
                    _buildButtons(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
