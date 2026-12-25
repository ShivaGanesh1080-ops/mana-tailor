import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../config/app_config.dart';
import '../../core/calendar_date.dart';
import '../../data/models.dart';
import '../../flow/order_draft.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/contact_buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/order_card.dart';
import '../widgets/page_frame.dart';
import '../widgets/talk_frame.dart';
import '../widgets/words.dart';
import 'backup_screen.dart';
import 'customers_screen.dart';
import 'date_change_screen.dart';
import 'delivered_screen.dart';
import 'designs_screen.dart';
import 'morning_screen.dart';
import 'order_flow_screen.dart';
import 'order_view_screen.dart';
import 'settings_screen.dart';
import 'voice_check_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<OrderSummary>? _orders;
  OrderDraft? _draft;

  /// The last status tapped here and what it was before, for Undo.
  ({OrderSummary before, OrderStatus now})? _changed;

  /// Another page is open, so the morning page must not appear on top.
  var _away = true;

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
    _away = false;
    await _maybeMorning();
  }

  Future<void> _maybeMorning() async {
    if (_away || !mounted) return;
    _away = true;
    final due = await AppScope.read(context).morningIsDue();
    if (!mounted) return;
    _away = false;
    if (due) await _open(const MorningScreen());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Something may have been installed or allowed in the phone's settings,
    // the reminder may have been tapped, or it may be a new day.
    final app = AppScope.read(context);
    unawaited(app.checkVoice());
    unawaited(app.planReminders());
    unawaited(_reload());
    unawaited(_maybeMorning());
  }

  Future<void> _reload() async {
    final app = AppScope.read(context);
    final orders = await app.orders.open();
    final draft = await app.unfinishedOrder();
    if (mounted) {
      setState(() {
        _orders = orders;
        _draft = draft;
      });
    }
  }

  Future<void> _open(Widget screen) async {
    _away = true;
    _changed = null;
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => screen));
    _away = false;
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

  Future<void> _setStatus(
    OrderSummary o,
    OrderStatus status, {
    bool undo = false,
  }) async {
    await AppScope.read(context).orders.setStatus(o.id, status);
    _changed = undo ? null : (before: o, now: status);
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lang = context.lang;
    final today = app.today;
    final orders = _orders;
    final draft = _draft;
    final voiceMissing = app.listen != null && !app.voiceReady;
    final late = <OrderSummary>[];
    final due = <OrderSummary>[];
    final later = <CalendarDate, List<OrderSummary>>{};
    for (final o in orders ?? const <OrderSummary>[]) {
      if (o.deliveryDate.isBefore(today)) {
        late.add(o);
      } else if (o.deliveryDate == today) {
        due.add(o);
      } else {
        later.putIfAbsent(o.deliveryDate, () => []).add(o);
      }
    }
    Widget card(OrderSummary o, {bool showDate = false}) => Padding(
      key: ValueKey(o.id),
      padding: const EdgeInsets.only(bottom: 14),
      child: OrderCard(
        order: o,
        today: today,
        showDate: showDate,
        onTap: () => _open(OrderViewScreen(orderId: o.id)),
        onStatus: (s) => _setStatus(o, s),
      ),
    );
    return Scaffold(
      bottomNavigationBar: _undoBar(),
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
            const SizedBox(height: 14),
            Center(
              child: MicButton(
                size: 180,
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
            const SizedBox(height: 14),
            ChoicePair(
              first: ({required narrow}) => TailorButton(
                narrow: narrow,
                icon: Icons.edit_calendar_rounded,
                label: context.t(T.changeDate),
                onPressed: () => _open(const DateChangeScreen()),
              ),
              second: ({required narrow}) => TailorButton(
                narrow: narrow,
                icon: Icons.people_alt_rounded,
                label: context.t(T.customers),
                onPressed: () => _open(const CustomersScreen()),
              ),
            ),
            if (voiceMissing) ...[
              const SizedBox(height: 18),
              NoticeCard(
                context.t(T.voiceNeedsHelp),
                onTap: () => _open(const VoiceCheckScreen()),
              ),
            ],
            if (app.reminderOn &&
                app.reminderAllowed == false &&
                orders != null &&
                orders.isNotEmpty) ...[
              const SizedBox(height: 18),
              NoticeCard(
                context.t(T.reminderBlocked),
                onTap: app.askReminderPermission,
              ),
            ],
            if (app.backupIsDue && orders != null) ...[
              const SizedBox(height: 18),
              NoticeCard(
                context.t(T.backupReminder),
                onTap: () => _open(const BackupScreen()),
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
            if (orders != null) ...[
              if (late.isNotEmpty) ...[
                _Section(
                  '${context.t(T.overdue)}: ${late.length}',
                  icon: Icons.warning_amber_rounded,
                  color: AppColors.overdue,
                ),
                for (final o in late) card(o, showDate: true),
              ],
              _Section(
                due.isEmpty
                    ? context.t(T.dueToday)
                    : '${context.t(T.dueToday)}: ${due.length}',
                icon: Icons.today_rounded,
              ),
              if (due.isEmpty)
                Words(context.t(T.noneToday), style: AppText.label),
              for (final o in due) card(o),
              if (later.isNotEmpty)
                _Section(context.t(T.upcoming), icon: Icons.upcoming_rounded),
              for (final MapEntry(key: day, value: list) in later.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 4),
                  child: Words(
                    '${day.weekdayName(lang)}, ${day.dayMonth(lang)}'
                    '${day.year == today.year ? '' : ' ${day.year}'}'
                    '${list.length == 1 ? '' : ' – ${list.length} '
                              '${context.t(T.orders)}'}',
                    style: AppText.label,
                  ),
                ),
                if (list.length > app.dayLimit) ...[
                  NoticeCard(context.t(T.tooMany)),
                  const SizedBox(height: 14),
                ],
                for (final o in list) card(o),
              ],
            ],
            const SizedBox(height: 14),
            TailorButton(
              icon: Icons.photo_library_rounded,
              label: context.t(T.designs),
              look: ButtonLook.plain,
              onPressed: () => _open(const DesignsScreen()),
            ),
            const SizedBox(height: 14),
            TailorButton(
              icon: Icons.handshake_rounded,
              label: context.t(T.deliveredList),
              look: ButtonLook.plain,
              onPressed: () => _open(const DeliveredScreen()),
            ),
          ],
        ),
      ),
    );
  }

  /// After a tap on a status: what was done, Undo, and telling the customer
  /// when it is ready.
  Widget? _undoBar() {
    final change = _changed;
    if (change == null) return null;
    final o = change.before;
    final (icon, color) = statusLook(change.now);
    return DecoratedBox(
      key: ValueKey((o.id, change.now)),
      decoration: const BoxDecoration(
        color: Color(0xFFF5E7CC),
        border: Border(top: BorderSide(color: Color(0x334B0A1F), width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .5,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      Icon(icon, color: color, size: 32),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Words(
                          '${o.customer.name} – '
                          '${context.t(T.status(change.now))}',
                          style: AppText.label.copyWith(color: color),
                        ),
                      ),
                    ],
                  ),
                ),
                HeaderButton(
                  icon: Icons.undo_rounded,
                  label: context.t(T.undo),
                  onPressed: () => _setStatus(o, o.status, undo: true),
                ),
                if (change.now == OrderStatus.ready)
                  ContactButtons(
                    customer: o.customer,
                    message: context.t(
                      T.readyMessage(
                        o.customer.name,
                        o.garment.names,
                        o.balance,
                        AppScope.of(context).shopName,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(
    this.text, {
    required this.icon,
    this.color = AppColors.maroon,
  });
  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Row(
      children: [
        Icon(icon, size: 32, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            header: true,
            child: Words(text, style: AppText.display.copyWith(color: color)),
          ),
        ),
      ],
    ),
  );
}
