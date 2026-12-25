import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../config/app_config.dart';
import '../../data/models.dart';
import '../../flow/order_draft.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/garment_glyph.dart';
import '../widgets/page_frame.dart';
import 'order_flow_screen.dart';
import 'order_view_screen.dart';
import 'settings_screen.dart';
import 'voice_check_screen.dart';
import '../widgets/words.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<OrderSummary>? _orders;
  OrderDraft? _draft;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start());
  }

  Future<void> _start() async {
    final app = AppScope.read(context);
    await _reload();
    await app.checkVoice();
    // The first time, always explain the voice and ask for the microphone.
    if (mounted && !app.voiceIntroSeen) {
      await app.markVoiceIntroSeen();
      if (mounted) await _open(const VoiceCheckScreen());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Something may have been installed or allowed in the phone's settings.
    if (state == AppLifecycleState.resumed) {
      unawaited(AppScope.read(context).checkVoice());
    }
  }

  Future<void> _reload() async {
    final app = AppScope.read(context);
    final orders = await app.orders.recent();
    final draft = await app.unfinishedOrder();
    if (mounted) {
      setState(() {
        _orders = orders;
        _draft = draft;
      });
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _reload();
  }

  Future<void> _discardDraft() async {
    final yes = await askToConfirm(
      context,
      question: context.t(T.discardQuestion),
      action: context.t(T.discard),
      icon: Icons.delete_rounded,
      cancel: context.t(T.keep),
    );
    if (!yes || !mounted) return;
    await AppScope.read(context).discardUnfinished();
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lang = context.lang;
    final orders = _orders;
    final draft = _draft;
    final voiceMissing = app.listen != null && !app.voiceReady;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  header: true,
                  child: Words(
                    context.t(AppConfig.appName),
                    style: AppText.display.copyWith(fontSize: 34),
                  ),
                ),
                HeaderButton(
                  icon: Icons.settings_rounded,
                  label: context.t(T.settings),
                  onPressed: () => _open(const SettingsScreen()),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Center(
              child: MicButton(
                size: 200,
                label: context.t(T.newOrder),
                onPressed: () => _open(const OrderFlowScreen()),
              ),
            ),
            const SizedBox(height: 8),
            ExcludeSemantics(
              child: Words(
                context.t(T.newOrder),
                textAlign: TextAlign.center,
                style: AppText.display.copyWith(fontSize: 34),
              ),
            ),
            if (voiceMissing) ...[
              const SizedBox(height: 18),
              NoticeCard(
                context.t(T.voiceNeedsHelp),
                onTap: () => _open(const VoiceCheckScreen()),
              ),
            ],
            if (draft != null) ...[
              const SizedBox(height: 18),
              FabricCard(
                color: const Color(0xFFFFEFC9),
                thread: AppColors.maroon,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Words(context.t(T.unfinished), style: AppText.body),
                    Words(
                      [
                        draft.name,
                        ?draft.garment?.name(lang),
                      ].where((s) => s.isNotEmpty).join(' – '),
                      style: AppText.label.copyWith(fontSize: 26),
                    ),
                    const SizedBox(height: 12),
                    TailorButton(
                      icon: Icons.play_arrow_rounded,
                      label: context.t(T.resume),
                      onPressed: () => _open(OrderFlowScreen(resume: draft)),
                    ),
                    const SizedBox(height: 12),
                    TailorButton(
                      icon: Icons.delete_rounded,
                      label: context.t(T.discard),
                      look: ButtonLook.plain,
                      onPressed: _discardDraft,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 26),
            Heading(context.t(T.savedOrders)),
            const SizedBox(height: 10),
            if (orders != null && orders.isEmpty)
              Words(context.t(T.noOrders), style: AppText.label),
            for (final o in orders ?? const <OrderSummary>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: FabricCard(
                  onTap: () => _open(OrderViewScreen(orderId: o.id)),
                  child: Row(
                    children: [
                      GarmentGlyph(code: o.garment.code, size: 60),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Words(
                              o.customer.name,
                              style: AppText.label.copyWith(fontSize: 26),
                            ),
                            Words(o.garment.name(lang), style: AppText.body),
                            Words(
                              '${context.t(T.delivery)}: '
                              '${o.deliveryDate.full(lang)}',
                              style: AppText.body,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
