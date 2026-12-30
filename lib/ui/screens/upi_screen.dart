import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/upi.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/page_frame.dart';
import '../widgets/pay_card.dart';
import '../widgets/words.dart';
import 'text_entry_screen.dart';

/// Where customers' money goes. A wrong letter would pay a stranger, so the
/// code is shown to be tried once with another phone.
class UpiScreen extends StatelessWidget {
  const UpiScreen({super.key});

  Future<void> _enter(BuildContext context) async {
    final app = AppScope.read(context);
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => TextEntryScreen(
          title: T.upiId,
          help: T.upiHelp,
          initial: app.upiId ?? '',
          keyboard: TextInputType.emailAddress,
          clean: Upi.clean,
          problem: T.upiWrong,
        ),
      ),
    );
    if (id != null) await app.setUpiId(id);
  }

  Future<void> _remove(BuildContext context) async {
    final app = AppScope.read(context);
    final yes = await askToConfirm(
      context,
      question: '${context.t(T.removePayment)} ${app.upiId}',
      action: context.t(T.remove),
      icon: Icons.delete_rounded,
      cancel: context.t(T.keep),
    );
    if (yes) await app.setUpiId(null);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final id = app.upiId;
    return PageFrame(
      body: [
        Heading(context.t(T.upiId)),
        if (id == null)
          Words(context.t(T.upiWhy), style: AppText.body)
        else ...[
          NoticeCard(context.t(T.upiCheck)),
          Semantics(
            label: id,
            child: AspectRatio(
              aspectRatio: PayCardPainter.shape,
              child: CustomPaint(
                painter: PayCardPainter(upiId: id, shop: app.shopName),
              ),
            ),
          ),
          TailorButton(
            icon: Icons.delete_rounded,
            label: context.t(T.remove),
            look: ButtonLook.plain,
            onPressed: () => _remove(context),
          ),
        ],
      ],
      bottom: [
        TailorButton(
          icon: Icons.edit_rounded,
          label: context.t(T.upiEnter),
          look: ButtonLook.primary,
          onPressed: () => _enter(context),
        ),
      ],
    );
  }
}
