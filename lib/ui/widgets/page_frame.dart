import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import 'buttons.dart';
import 'fabric.dart';
import 'words.dart';

/// Page layout: a header with a labelled Back button, a scrolling middle and
/// the main action fixed at the bottom. When letters are very large or the
/// screen is short, everything scrolls together instead, so nothing can be
/// cut off.
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.body,
    this.bottom = const [],
    this.onBack,
    this.headerAction,
    this.scrollController,
    this.lazy = false,
  });

  /// For long lists: only what is near the screen is built.
  final bool lazy;

  final List<Widget> body;
  final List<Widget> bottom;
  final VoidCallback? onBack;
  final Widget? headerAction;
  final ScrollController? scrollController;

  static bool isTight(BuildContext context) {
    final media = MediaQuery.of(context);
    final scale = media.textScaler.scale(20) / 20;
    return media.size.height / scale < 620;
  }

  @override
  Widget build(BuildContext context) {
    final tight = isTight(context);
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            HeaderButton(
              icon: Icons.arrow_back_rounded,
              label: context.t(T.back),
              onPressed: onBack ?? () => Navigator.maybePop(context),
            ),
            ?headerAction,
          ],
        ),
      ),
    );
    List<Widget> spaced(List<Widget> items) => [
      for (final (i, w) in items.indexed) ...[
        if (i > 0) const SizedBox(height: 14),
        w,
      ],
    ];
    final content = [
      if (tight) header,
      ...spaced([...body, if (tight) ...bottom]),
    ];
    final side = tight ? 12.0 : 18.0;
    final padding = EdgeInsets.fromLTRB(side, tight ? 0 : 8, side, 20);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (!tight) header,
            Expanded(
              child: lazy
                  ? ListView(
                      controller: scrollController,
                      padding: padding,
                      children: content,
                    )
                  : SingleChildScrollView(
                      controller: scrollController,
                      padding: padding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: content,
                      ),
                    ),
            ),
            if (!tight && bottom.isNotEmpty)
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: Color(0xFFF5E7CC),
                  border: Border(
                    top: BorderSide(color: Color(0x334B0A1F), width: 2),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: spaced(bottom),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class HeaderButton extends StatelessWidget {
  const HeaderButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color = AppColors.maroon,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: color,
      minimumSize: const Size(Sizes.touch, Sizes.touch),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      textStyle: AppText.label,
    ),
    icon: Icon(icon, size: 30),
    label: Words(label),
  );
}

/// A page title or question.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.align = TextAlign.start});
  final String text;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Words(text, style: AppText.display, textAlign: align),
  );
}

enum NoticeKind { info, problem }

/// A message with an icon, so meaning never depends on colour alone.
class NoticeCard extends StatelessWidget {
  const NoticeCard(
    this.text, {
    super.key,
    this.kind = NoticeKind.problem,
    this.onTap,
  });
  final String text;
  final NoticeKind kind;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final problem = kind == NoticeKind.problem;
    return Semantics(
      liveRegion: true,
      child: FabricCard(
        onTap: onTap,
        color: problem ? const Color(0xFFFFE9D6) : const Color(0xFFE0F1EC),
        thread: problem ? AppColors.overdue : AppColors.peacock,
        child: Row(
          children: [
            Icon(
              problem
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_rounded,
              size: 34,
              color: problem ? AppColors.overdue : AppColors.peacock,
            ),
            const SizedBox(width: 12),
            Expanded(child: Words(text, style: AppText.label)),
          ],
        ),
      ),
    );
  }
}

/// Asks a yes/no question on its own page-wide card. True for the action.
Future<bool> askToConfirm(
  BuildContext context, {
  required String question,
  required String action,
  required IconData icon,
  required String cancel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: AppColors.ivory,
        insetPadding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Heading(question),
              const SizedBox(height: 20),
              TailorButton(
                icon: Icons.arrow_back_rounded,
                label: cancel,
                look: ButtonLook.primary,
                onPressed: () => Navigator.pop(context, false),
              ),
              const SizedBox(height: 14),
              TailorButton(
                icon: icon,
                label: action,
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ),
      ),
    ) ??
    false;
