import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ble/ble_connection_coordinator.dart';
import '../ble/ble_pairing_store.dart';
import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import 'clean_widgets.dart';

typedef BlePairingPromptLauncher =
    Future<bool?> Function({
      required BuildContext context,
      BleConnectionCoordinator? coordinator,
    });

/// Opens the pairing dialog, saves the code, and authenticates the connected
/// board. A `null` result means the user cancelled the dialog.
Future<bool?> promptForBlePairingCode({
  required BuildContext context,
  BleConnectionCoordinator? coordinator,
}) async {
  final target = coordinator ?? BleConnectionCoordinator.instance;
  final generation = target.pairingConnectionGeneration;
  final navigator = Navigator.of(context, rootNavigator: true);
  var expired = false;
  final route = DialogRoute<bool>(
    context: context,
    // Closing the dialog cancels pairing and disconnects the robot, so a
    // stray tap beside it must not do that. Cancel and Back still close it.
    barrierDismissible: false,
    barrierColor: CleanPalette.ink.withValues(alpha: 0.4),
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    builder: (_) => PairingCodeDialog(
      replacingSavedCode:
          target.state.recoveryOutcome ==
              BleRecoveryOutcome.credentialMismatchSuspected ||
          target.state.recoveryOutcome == BleRecoveryOutcome.credentialRejected,
      onPair: (code) async {
        if (generation != target.pairingConnectionGeneration) {
          return const BlePairingAttemptResult(
            ready: false,
            failure: BlePairingFailure.protocolError,
          );
        }
        final result = await target.savePairingCode(code);
        if (generation != target.pairingConnectionGeneration) {
          return const BlePairingAttemptResult(
            ready: false,
            failure: BlePairingFailure.protocolError,
          );
        }
        return result;
      },
    ),
  );
  void closeExpiredSession() {
    if (generation == target.pairingConnectionGeneration) return;
    expired = true;
    // Pop when on top so route observers (Home's RSSI polling) hear the
    // page under it is back on top; removeRoute tells them nothing.
    if (route.isCurrent) {
      navigator.pop();
    } else if (route.isActive) {
      navigator.removeRoute(route);
    }
  }

  final subscription = target.stream.listen((_) => closeExpiredSession());
  try {
    final completion = navigator.push<bool>(route);
    closeExpiredSession();
    final paired = await completion;
    if (!expired &&
        paired != true &&
        generation == target.pairingConnectionGeneration) {
      await target.cancelPairing(generation);
    }
    return expired ? null : paired;
  } finally {
    unawaited(subscription.cancel());
  }
}

/// A keyboard-safe dialog for entering the BLE PIN configured on a board.
class PairingCodeDialog extends StatefulWidget {
  const PairingCodeDialog({
    super.key,
    this.onPair,
    this.replacingSavedCode = false,
  });

  /// The full dialog's width: the screen minus 24 px each side, up to this.
  /// Fixed, so it does not grow or shrink with its text.
  static const double maxWidth = 360;

  final bool replacingSavedCode;

  final Future<BlePairingAttemptResult> Function(String code)? onPair;

  @override
  State<PairingCodeDialog> createState() => _PairingCodeDialogState();
}

class _PairingCodeDialogState extends State<PairingCodeDialog> {
  /// Below this much height (screen minus keyboard and safe areas) the full
  /// layout leaves only Cancel and Pair visible, e.g. a landscape phone with
  /// the keyboard up. The dialog then becomes one row: code, Cancel, Pair.
  static const double compactBelowHeight = 300;

  final _controller = TextEditingController();

  // The field moves between the two layouts when the keyboard opens. A
  // GlobalKey and an owned FocusNode keep its state, so it stays focused and
  // the keyboard stays up instead of closing and flipping the layout back.
  final _fieldKey = GlobalKey();
  final _focusNode = FocusNode();
  bool _showValidationError = false;
  bool _submitting = false;
  String? _pairingError;

  bool get _isValid => secretFromBlePairingCode(_controller.text) != null;

  Future<void> _submit() async {
    if (!_isValid || _submitting) {
      setState(() => _showValidationError = true);
      return;
    }
    final onPair = widget.onPair;
    if (onPair == null) {
      Navigator.of(context).pop(_controller.text);
      return;
    }
    setState(() {
      _submitting = true;
      _pairingError = null;
    });
    final result = await onPair(_controller.text);
    if (!mounted) return;
    if (result.ready) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = false;
      _pairingError = switch (result.failure) {
        BlePairingFailure.codeRejected => 'Wrong PIN. Try again.',
        BlePairingFailure.timeout || BlePairingFailure.protocolError =>
          'Your robot did not answer. Try again.',
        BlePairingFailure.storageError =>
          'Paired, but the PIN was not saved. Try again.',
        _ => 'Pairing failed. Try again.',
      };
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Space the dialog really gets: its box (already smaller when a
        // Scaffold or SafeArea took the keyboard/insets out) minus any
        // keyboard and safe-area insets still reported to it.
        final media = MediaQuery.of(context);
        final boxHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : media.size.height;
        final availableHeight =
            boxHeight - media.viewInsets.bottom - media.padding.vertical;
        // While the code is being checked, Back cannot close the dialog:
        // that would cancel pairing mid-handshake and disconnect.
        return PopScope(
          canPop: !_submitting,
          child: availableHeight < compactBelowHeight
              ? _buildCompact(context)
              : _buildFull(context),
        );
      },
    );
  }

  static final _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(CleanRadius.xl),
    side: const BorderSide(color: CleanPalette.border),
  );

  OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(CleanRadius.md),
        borderSide: BorderSide(color: color, width: width),
      );

  Widget _buildField({required bool compact}) {
    final valid = _isValid;
    return TextField(
      key: _fieldKey,
      focusNode: _focusNode,
      controller: _controller,
      enabled: !_submitting,
      textInputAction: TextInputAction.done,
      cursorColor: CleanPalette.ink,
      autofocus: true,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.characters,
      maxLength: 16,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
      ],
      onChanged: (_) => setState(() {
        _pairingError = null;
      }),
      onSubmitted: (_) => _submit(),
      // Large and spaced, so each letter is easy to check.
      style: const TextStyle(
        color: CleanPalette.ink,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 2,
      ),
      decoration: InputDecoration(
        isDense: compact,
        // One row on short screens: the hint is the only title there.
        hintText: compact ? 'Enter PIN' : 'e.g. PBROBOT1',
        hintStyle: const TextStyle(
          color: CleanPalette.inkMuted,
          fontSize: 18,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        helperText: compact ? null : 'Letters and numbers · 8–16',
        helperStyle: CleanText.bodySmall.copyWith(fontSize: 12.5),
        helperMaxLines: 2,
        // The 0/16 counter would add a line the compact row has no room for.
        counterText: compact ? '' : null,
        counterStyle: CleanText.bodySmall.copyWith(
          fontSize: 12.5,
          fontFeatures: CleanText.tabular,
        ),
        errorMaxLines: compact ? 2 : 4,
        errorStyle: const TextStyle(
          color: CleanPalette.danger,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        errorText:
            _pairingError ??
            (_showValidationError && !valid
                ? 'Use 8–16 letters or numbers.'
                : null),
        prefixIcon: const Icon(Icons.key_rounded, color: CleanPalette.inkSoft),
        filled: true,
        fillColor: CleanPalette.surface,
        contentPadding: compact
            ? null
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        border: _border(CleanPalette.border),
        enabledBorder: _border(CleanPalette.border),
        disabledBorder: _border(CleanPalette.border),
        focusedBorder: _border(CleanPalette.ink, 1.5),
        errorBorder: _border(CleanPalette.danger),
        focusedErrorBorder: _border(CleanPalette.danger, 1.5),
      ),
    );
  }

  Widget _buildCancel() => CleanSecondaryButton(
    label: 'Cancel',
    height: CleanSpace.minTap,
    onPressed: _submitting ? null : () => Navigator.of(context).pop(),
  );

  Widget _buildPair() => CleanPrimaryButton(
    label: _submitting ? 'Checking…' : 'Pair',
    height: CleanSpace.minTap,
    busy: _submitting,
    onPressed: _isValid && !_submitting ? _submit : null,
  );

  /// One row for short screens: the field's hint is the title.
  Widget _buildCompact(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      backgroundColor: CleanPalette.surface,
      surfaceTintColor: Colors.transparent,
      shape: _shape,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.replacingSavedCode)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Your saved PIN no longer works. Enter the new PIN.',
                    style: CleanText.bodySmall,
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildField(compact: true)),
                  const SizedBox(width: 8),
                  SizedBox(width: 108, child: _buildCancel()),
                  const SizedBox(width: 8),
                  SizedBox(width: 132, child: _buildPair()),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFull(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(CleanSpace.xxl),
      backgroundColor: CleanPalette.surface,
      surfaceTintColor: Colors.transparent,
      shape: _shape,
      child: SizedBox(
        width: PairingCodeDialog.maxWidth,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: CleanIconWell(icon: Icons.key_rounded, size: 52),
              ),
              const SizedBox(height: 14),
              const Text(
                'Enter PIN',
                textAlign: TextAlign.center,
                style: CleanText.title,
              ),
              const SizedBox(height: 6),
              Text(
                widget.replacingSavedCode
                    ? 'Your saved PIN no longer works. Enter the new PIN.'
                    : 'Use the PIN set on your robot.',
                textAlign: TextAlign.center,
                style: CleanText.body,
              ),
              const SizedBox(height: CleanSpace.xl),
              _buildField(compact: false),
              const SizedBox(height: CleanSpace.lg),
              Row(
                children: [
                  Expanded(child: _buildCancel()),
                  const SizedBox(width: 10),
                  Expanded(child: _buildPair()),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
