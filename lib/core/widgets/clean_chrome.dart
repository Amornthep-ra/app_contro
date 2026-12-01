// lib/core/widgets/clean_chrome.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/clean_palette.dart';
import '../ui/clean_tokens.dart';
import 'clean_widgets.dart';
import 'pb_logo_mark.dart';

/// Page frame pieces of the clean style: app bar, brand header, back
/// button, dialogs and the bottom-sheet frame.

/// The app bar's background once the page scrolls: the canvas colour and a
/// hairline, nothing frosted.
class CleanBarBackground extends StatelessWidget {
  const CleanBarBackground({super.key, required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 180),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: CleanPalette.canvas,
            border: Border(bottom: BorderSide(color: CleanPalette.border)),
          ),
          child: SizedBox.expand(),
        ),
      ),
    );
  }
}

/// A transparent app bar over a [CleanPalette.canvas] page: [title] on the
/// left (after an optional Back button), [actions] on the right, and a
/// hairline once [scrolled].
PreferredSizeWidget cleanAppBar({
  required BuildContext context,
  required Widget title,
  required bool scrolled,
  bool showBack = false,
  List<Widget> actions = const [],
  double toolbarHeight = 64,
}) {
  return AppBar(
    toolbarHeight: toolbarHeight,
    automaticallyImplyLeading: false,
    // Back's 44 px disc lines up with the page content.
    leadingWidth: showBack ? CleanSpace.page - 2 + CleanSpace.minTap : null,
    leading: showBack
        ? const Align(
            alignment: Alignment.centerRight,
            child: CleanBackButton(),
          )
        : null,
    title: title,
    centerTitle: false,
    titleSpacing: showBack ? CleanSpace.sm : CleanSpace.page,
    actions: [
      ...actions,
      const SizedBox(width: CleanSpace.page - 2),
    ],
    elevation: 0,
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    shadowColor: Colors.transparent,
    scrolledUnderElevation: 0,
    flexibleSpace: CleanBarBackground(visible: scrolled),
    systemOverlayStyle: SystemUiOverlayStyle.dark,
  );
}

/// A page title for [cleanAppBar].
class CleanPageTitle extends StatelessWidget {
  const CleanPageTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: CleanText.title,
  );
}

/// Round Back button for page headers (tooltip "Back").
class CleanBackButton extends StatelessWidget {
  const CleanBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return CleanIconButton(
      icon: Icons.arrow_back_rounded,
      tooltip: 'Back',
      onPressed: () {
        HapticFeedback.selectionClick();
        final handler = onPressed;
        if (handler != null) {
          handler();
        } else {
          Navigator.maybePop(context);
        }
      },
    );
  }
}

/// The PB logo, "PB Controller" and a spaced "PRINCEBOT" (Home's header).
class PbBrandHeader extends StatelessWidget {
  const PbBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: const SizedBox.square(
            dimension: 40,
            child: PbLogoMark(showWordmark: false),
          ),
        ),
        const SizedBox(width: CleanSpace.md),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PB Controller',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CleanText.title,
              ),
              const SizedBox(height: CleanSpace.xxs),
              Text(
                'PRINCEBOT',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CleanText.caption.copyWith(letterSpacing: 1.6),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Asks a yes / no question in a white dialog. Returns true for
/// [confirmLabel]; false for Cancel, a tap outside or Back.
Future<bool> showCleanConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  required IconData icon,
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: cancelLabel,
    barrierColor: CleanPalette.ink.withValues(alpha: 0.32),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogContext, _, __) {
      final tone = destructive ? CleanPalette.danger : CleanPalette.ink;
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(CleanSpace.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Material(
                color: CleanPalette.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(CleanRadius.xl),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CleanIconWell(
                          icon: icon,
                          size: 52,
                          tone: tone,
                          background: tone.withValues(alpha: .08),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: CleanText.title,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: CleanText.body,
                        ),
                        const SizedBox(height: CleanSpace.xl),
                        Row(
                          children: [
                            Expanded(
                              child: CleanSecondaryButton(
                                label: cancelLabel,
                                height: CleanSpace.minTap,
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(false),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: destructive
                                  ? _DangerButton(
                                      label: confirmLabel,
                                      onPressed: () =>
                                          Navigator.of(dialogContext).pop(true),
                                    )
                                  : CleanPrimaryButton(
                                      label: confirmLabel,
                                      height: CleanSpace.minTap,
                                      onPressed: () =>
                                          Navigator.of(dialogContext).pop(true),
                                    ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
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
  return result ?? false;
}

/// A red pill for the confirm button of a destructive dialog.
class _DangerButton extends StatelessWidget {
  const _DangerButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: CleanPalette.danger,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: CleanSpace.minTap),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CleanText.button.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The white frame of a bottom sheet: a grab handle, a fixed [header], a
/// [body] that scrolls on its own, and a fixed [footer], so the footer's
/// buttons always show. Height is capped at [maxHeight].
class CleanSheetFrame extends StatelessWidget {
  const CleanSheetFrame({
    super.key,
    required this.header,
    required this.body,
    required this.footer,
    required this.maxHeight,
    this.scrollController,
  });

  final Widget header;
  final Widget body;
  final Widget footer;
  final double maxHeight;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(CleanSpace.md),
        child: Material(
          color: CleanPalette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CleanRadius.xl),
            side: const BorderSide(color: CleanPalette.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                CleanSpace.lg,
                CleanSpace.sm,
                CleanSpace.lg,
                CleanSpace.sm,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: CleanSpace.sm),
                      decoration: BoxDecoration(
                        color: CleanPalette.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  header,
                  const SizedBox(height: 10),
                  Flexible(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      // Own ink layer, so row highlights scroll and clip
                      // with the list instead of painting under the footer.
                      child: Material(
                        type: MaterialType.transparency,
                        child: body,
                      ),
                    ),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: CleanPalette.border,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: CleanSpace.sm),
                    child: footer,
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
