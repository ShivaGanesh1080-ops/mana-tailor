import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../../services/phone.dart';
import '../screens/number_entry_screen.dart';
import '../theme/app_theme.dart';
import 'buttons.dart';
import 'page_frame.dart';
import 'pay_card.dart';
import 'talk_frame.dart';
import 'words.dart';

/// Call and WhatsApp, with the message already written. Asks for the number
/// when it is missing, and offers an ordinary message when WhatsApp cannot be
/// opened.
class ContactButtons extends StatefulWidget {
  const ContactButtons({
    super.key,
    required this.customer,
    required this.message,
    this.onMobile,
    this.beforeOpening,
    this.payRupees,
    this.openNow = false,
  });
  final Customer customer;
  final String message;

  /// The number was added here.
  final ValueChanged<String>? onMobile;
  final VoidCallback? beforeOpening;

  /// Still to be paid. A QR code for it goes along when the shop has a UPI ID.
  final int? payRupees;

  /// Opens WhatsApp by itself, once, when there is a number.
  final bool openNow;

  @override
  State<ContactButtons> createState() => ContactButtonsState();
}

class ContactButtonsState extends State<ContactButtons> {
  String? _added;
  var _noWhatsApp = false;
  var _cannotOpen = false;

  final _notice = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.openNow && _mobile != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(whatsApp());
      });
    }
  }

  bool _hasQr(AppState app) => app.upiId != null && (widget.payRupees ?? 0) > 0;

  /// What went wrong appears under the buttons: bring it into view.
  void _showNotice() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final at = _notice.currentContext;
    if (at != null && at.mounted) {
      Scrollable.ensureVisible(
        at,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    }
  });

  String? get _mobile => _added ?? widget.customer.mobile;

  Future<void> _addMobile() async {
    widget.beforeOpening?.call();
    final app = AppScope.read(context);
    final mobile = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const NumberEntryScreen.mobile()),
    );
    if (mobile == null) return;
    await app.customers.setMobile(widget.customer.id, mobile);
    widget.onMobile?.call(mobile);
    if (mounted) setState(() => _added = mobile);
  }

  Future<bool> _open(Future<bool> Function(PhoneLinks, String mobile) open) {
    widget.beforeOpening?.call();
    return open(AppScope.read(context).phone, _mobile!);
  }

  Future<void> _call() async {
    final ok = await _open((phone, m) => phone.call(m));
    if (mounted) setState(() => _cannotOpen = !ok);
    if (!ok) _showNotice();
  }

  /// Also used when the person says yes to "send a WhatsApp?".
  Future<void> whatsApp({bool withQr = true}) async {
    if (_mobile == null) {
      await _addMobile();
      if (_mobile == null || !mounted) return;
    }
    final app = AppScope.read(context);
    final picture = withQr && _hasQr(app)
        ? await app.payPictures.make(
            PayCardPainter(
              upiId: app.upiId!,
              shop: app.shopName,
              rupees: widget.payRupees,
            ),
          )
        : null;
    if (!mounted) return;
    var ok = false;
    if (picture != null) {
      ok = await _open(
        (phone, m) => phone.whatsAppPicture(m, widget.message, picture),
      );
    }
    if (!ok && mounted) {
      ok = await _open((phone, m) => phone.whatsApp(m, widget.message));
    }
    if (mounted) setState(() => _noWhatsApp = !ok);
    if (!ok) _showNotice();
  }

  Future<void> _sms() async {
    final ok = await _open((phone, m) => phone.sms(m, widget.message));
    if (mounted) setState(() => _cannotOpen = !ok);
    if (!ok) _showNotice();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_mobile == null)
        TailorButton(
          icon: Icons.dialpad_rounded,
          label: context.t(T.addMobile),
          onPressed: _addMobile,
        )
      else ...[
        ChoicePair(
          first: ({required narrow}) => TailorButton(
            narrow: narrow,
            icon: Icons.phone_rounded,
            label: context.t(T.call),
            onPressed: _call,
          ),
          second: ({required narrow}) => TailorButton(
            narrow: narrow,
            icon: Icons.chat_rounded,
            label: context.t(T.whatsApp),
            onPressed: whatsApp,
          ),
        ),
        if (_hasQr(AppScope.of(context))) ...[
          const SizedBox(height: 10),
          TailorButton(
            icon: Icons.chat_bubble_outline_rounded,
            label: context.t(T.withoutQr),
            look: ButtonLook.plain,
            onPressed: () => whatsApp(withQr: false),
          ),
        ],
        const SizedBox(height: 8),
        Words(
          context.t(T.pressSend),
          style: AppText.body.copyWith(color: AppColors.inkSoft),
        ),
      ],
      Column(
        key: _notice,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_noWhatsApp) ...[
            const SizedBox(height: 14),
            NoticeCard(context.t(T.noWhatsApp)),
            const SizedBox(height: 14),
            TailorButton(
              icon: Icons.sms_rounded,
              label: context.t(T.sms),
              onPressed: _sms,
            ),
          ],
          if (_cannotOpen) ...[
            const SizedBox(height: 14),
            NoticeCard(context.t(T.cannotOpen)),
          ],
        ],
      ),
    ],
  );
}
