import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/calendar_date.dart';
import '../core/voice/answer_parser.dart';
import '../core/voice/date_parser.dart';
import '../core/voice/tokenizer.dart';
import '../data/models.dart';
import '../data/repositories/repositories.dart';
import '../l10n/texts.dart';
import '../services/voice.dart';
import 'conversation.dart';

enum MorningStep { finished, tell, end }

/// Reads today's customers, then asks about each order that is not ready.
class MorningController extends Conversation {
  MorningController({
    required this.orders,
    required this.today,
    required this.onMove,
    required this.onWhatsApp,
    this.onSaved,
    required super.input,
    required super.output,
    required super.listenReadiness,
    required super.lang,
    required super.fractionStyle,
  });

  final OrderRepository orders;
  final CalendarDate today;

  /// "No, tomorrow": the date-change page takes over with what was said.
  final Future<void> Function(OrderSummary order, String heard) onMove;
  final Future<void> Function(OrderSummary order) onWhatsApp;
  final VoidCallback? onSaved;

  List<OrderSummary> due = const [];
  List<OrderSummary> late = const [];
  List<OrderSummary> _toAsk = const [];
  var _index = 0;
  MorningStep step = MorningStep.finished;

  OrderSummary? get current => _toAsk.elementAtOrNull(_index);
  int get number => _index + 1;
  int get total => _toAsk.length;

  static bool concerns(OrderSummary o, CalendarDate today) =>
      !o.deliveryDate.isAfter(today) && o.status != OrderStatus.delivered;

  Future<void> start() async {
    final open = await orders.open();
    if (isDisposed) return;
    due = [
      for (final o in open)
        if (o.deliveryDate == today) o,
    ];
    late = [
      for (final o in open)
        if (o.deliveryDate.isBefore(today)) o,
    ];
    _toAsk = [
      for (final o in [...due, ...late])
        if (o.status != OrderStatus.ready) o,
    ];
    String list(List<OrderSummary> l) => l.map(_name).join('. ');
    final words = [
      tr(T.morning),
      if (due.isEmpty) tr(T.noneToday) else '${tr(T.dueToday)}: ${list(due)}',
      if (late.isNotEmpty) '${tr(T.overdue)}: ${list(late)}',
    ].join('. ');
    return _askCurrent(before: '$words.');
  }

  String _name(OrderSummary o) => '${o.customer.name}, ${o.garment.name(lang)}';

  Future<void> _askCurrent({String before = ''}) {
    unclearCount = 0;
    final o = current;
    if (o == null) {
      step = MorningStep.end;
      return ask(
        T.morningDone,
        say: '$before ${tr(T.morningDone)}'.trim(),
        listen: false,
      );
    }
    step = MorningStep.finished;
    return ask(
      T.askFinished,
      say: '$before ${_name(o)}, ${tr(T.askFinished)}'.trim(),
    );
  }

  @override
  Future<void> onHeard(Heard heard) async {
    final o = current;
    if (o == null) return;
    final yesNo = AnswerParser.yesNo(heard.text);
    if (step == MorningStep.tell) {
      return switch (yesNo) {
        YesNo.yes => tellByWhatsApp(),
        YesNo.no => next(),
        null => again(T.sayYesOrNo),
      };
    }
    final tokens = Tokenizer.tokens(heard.text);
    final parser = DateParser(today);
    final hasNewDate = [
      for (var i = 0; i < tokens.length; i++) parser.matchAt(tokens, i),
    ].nonNulls.any((m) => m.date.dates.any((d) => d != today));
    if (hasNewDate) {
      turn++;
      rest(null);
      await onMove(o, heard.text);
      return;
    }
    if (yesNo == YesNo.yes || _done.contains(tokens.join())) return finished();
    if (yesNo == YesNo.no || DateParser.saysNotDone(tokens)) return next();
    return again(T.sayYesOrNo);
  }

  static final _done = const {
    'అయిపోయింది', 'అయింది', 'అయ్యింది', 'రెడీ', 'పూర్తయింది', 'finished', //
    'done', 'ready', 'हो गया', 'हो गई', 'तैयार', 'முடிந்தது', 'முடிஞ்சது',
    'ரெடி', 'ஆச்சு',
  }.map(Tokenizer.key).toSet();

  Future<void> finished() async {
    final mine = ++turn;
    final o = current!;
    await orders.setStatus(o.id, OrderStatus.ready);
    if (mine != turn) return;
    onSaved?.call();
    unclearCount = 0;
    step = MorningStep.tell;
    return ask(T.askTell);
  }

  Future<void> tellByWhatsApp() {
    quiet();
    return onWhatsApp(current!);
  }

  Future<void> next() {
    _index++;
    return _askCurrent();
  }
}
