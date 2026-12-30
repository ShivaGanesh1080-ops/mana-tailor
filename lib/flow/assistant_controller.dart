import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/calendar_date.dart';
import '../core/voice/answer_parser.dart';
import '../core/voice/measurement_parser.dart';
import '../core/voice/name_sound.dart';
import '../core/voice/order_sentence.dart';
import '../core/voice/phrase_dictionary.dart';
import '../core/voice/shop_request.dart';
import '../core/voice/tokenizer.dart';
import '../data/models.dart';
import '../data/repositories/repositories.dart';
import '../l10n/msg.dart';
import '../l10n/texts.dart';
import '../services/voice.dart';
import 'conversation.dart';

enum AssistantStep { ask, choose, confirm, answer }

/// Answers questions about the shop's orders and does what is asked. Whatever
/// changes something is read back first and waits for a "yes".
class AssistantController extends Conversation {
  AssistantController({
    required this.orders,
    required this.garments,
    required this.fields,
    required this.now,
    required this.removeFiles,
    required this.onNewOrder,
    required this.onChangeDate,
    required super.input,
    required super.output,
    required super.listenReadiness,
    required super.lang,
    required super.fractionStyle,
    this.onSaved,
  });

  final OrderRepository orders;
  final PhraseDictionary garments;
  final PhraseDictionary fields;
  final DateTime Function() now;
  final Future<void> Function(List<String> fileNames) removeFiles;

  /// The sentence was a new order, or a new date for [OrderSummary].
  final void Function(String heard) onNewOrder;
  final void Function(OrderSummary order, String heard) onChangeDate;
  final VoidCallback? onSaved;

  AssistantStep step = AssistantStep.ask;
  ShopRequest? request;

  /// To choose from, or the answer.
  List<OrderSummary> shown = const [];

  /// The one order that is talked about.
  OrderDetails? details;
  bool saving = false;

  /// Set after an order became ready, to tell the customer.
  bool tellCustomer = false;

  var _heardText = '';
  List<String> _names = const [];

  CalendarDate get today => CalendarDate.fromDateTime(now());

  @override
  List<String> get hints => step == AssistantStep.confirm ? const [] : _names;

  @override
  Duration get patience =>
      Duration(milliseconds: step == AssistantStep.ask ? 1600 : 1200);

  /// [heard] is something already said on another page.
  Future<void> start({String? heard}) async {
    final all = await orders.recent(limit: 200);
    if (isDisposed) return;
    _names = {for (final o in all) o.customer.name}.toList();
    return heard == null ? askAgain() : _understand(heard);
  }

  Future<void> askAgain() {
    step = AssistantStep.ask;
    request = null;
    shown = const [];
    details = null;
    tellCustomer = false;
    return ask(T.askAnything);
  }

  String _name(OrderSummary o) => '${o.customer.name}, ${o.title.of(lang)}';

  @override
  Future<void> onHeard(Heard heard) async {
    final text = heard.text;
    if (step == AssistantStep.confirm) {
      switch (AnswerParser.yesNo(text)) {
        case YesNo.yes:
          return approve();
        case YesNo.no:
          return askAgain();
        case null:
          break;
      }
    }
    if (step == AssistantStep.choose) {
      final which = AnswerParser.firstOrSecond(text);
      if (which != null && shown.length == 2) return choose(shown[which]);
      final said = _parse(text);
      if (said.kind == null) {
        final found = _narrow(shown, said);
        if (found.length == 1) return choose(found.single);
        return again(T.notUnderstood);
      }
    }
    return _understand(text);
  }

  ShopRequest _parse(String text) =>
      ShopRequest.parse(text, garments: garments, today: today);

  Future<void> _understand(String text) async {
    final mine = ++turn;
    final asked = _parse(text);
    final sizes = OrderSentence.parse(
      text,
      fields: fields,
      garments: garments,
      today: today,
      nameFirst: true,
    ).measures(MeasurementParser(fields));
    if (asked.kind == RequestKind.newOrder || sizes.values.isNotEmpty) {
      quiet();
      return onNewOrder(text);
    }
    final open = await orders.open();
    // Something said about an old order is found too.
    final all = [...open, ...await orders.delivered(limit: 1000)];
    if (mine != turn) return;
    _heardText = text;
    details = null;
    tellCustomer = false;

    List<OrderSummary> only(bool Function(OrderSummary) test) => [
      for (final o in open)
        if ((asked.garment == null || o.garment.code == asked.garment) &&
            test(o))
          o,
    ];
    switch (asked.kind) {
      case RequestKind.listDay:
        final day = asked.date!;
        return _list(
          asked,
          T.ordersOn(day),
          only((o) => o.deliveryDate == day),
        );
      case RequestKind.listLate:
        return _list(
          asked,
          T.overdue,
          only((o) => o.deliveryDate.isBefore(today)),
        );
      case RequestKind.listReady:
        return _list(
          asked,
          T.readyOrders,
          only((o) => o.status == OrderStatus.ready),
        );
      case RequestKind.listUnpaid:
        final owing = [
          for (final o in all)
            if ((o.balance ?? 0) > 0) o,
        ];
        final total = owing.fold(0, (sum, o) => sum + o.balance!);
        return _list(
          asked,
          T.stillToCome,
          owing,
          extra: owing.isEmpty ? null : spoken.rupees(total),
          money: true,
        );
      case _:
        break;
    }

    final named = asked.words.isNotEmpty;
    final found = _narrow(all, asked);
    if (named && found.isEmpty) {
      // A name nobody has, with a garment: that is an order being given.
      if (asked.kind == null && asked.garment != null) {
        quiet();
        return onNewOrder(text);
      }
      step = AssistantStep.ask;
      return again(
        asked.kind == null ? T.askHelp : T.noOrderOf(asked.words.join(' ')),
        question: T.askAnything,
      );
    }
    if (!named &&
        (asked.kind == null || asked.garment != null && all.isEmpty)) {
      step = AssistantStep.ask;
      return again(T.askHelp, question: T.askAnything);
    }
    final kind = asked.kind ?? RequestKind.find;
    request = ShopRequest(
      kind: kind,
      words: asked.words,
      garment: asked.garment,
      date: asked.date,
      rupees: asked.rupees,
      byUpi: asked.byUpi,
    );
    final possible = [
      for (final o in found)
        if (switch (kind) {
          RequestKind.markReady => o.status.index < OrderStatus.ready.index,
          RequestKind.markStitching => o.status == OrderStatus.pending,
          RequestKind.markDelivered ||
          RequestKind.changeDate => o.status != OrderStatus.delivered,
          RequestKind.pay => (o.balance ?? 0) > 0,
          _ => true,
        })
          o,
    ];
    if (possible.isEmpty) {
      return _show(
        kind == RequestKind.pay ? T.nothingToPay : T.alreadyDone,
        found,
      );
    }
    // A question is answered for the orders still open, if there are any.
    final isOpen = [
      for (final o in possible)
        if (o.status != OrderStatus.delivered) o,
    ];
    final use = isOpen.isEmpty ? possible : isOpen;
    if (use.length == 1) return choose(use.single);
    if (kind == RequestKind.find || kind == RequestKind.balance) {
      return _show(
        kind == RequestKind.find ? T.foundOrders(use.length) : T.stillToCome,
        use,
        say: [
          for (final o in use.take(4))
            kind == RequestKind.find ? _about(o) : '${_name(o)}, ${_owes(o)}',
        ].join('. '),
      );
    }
    step = AssistantStep.choose;
    shown = use;
    unclearCount = 0;
    return ask(
      T.whichOne,
      say: use.length > 4
          ? null
          : '${tr(T.whichOne)} ${use.map(_name).join('. ')}.',
    );
  }

  /// The orders a sentence points to: whole names before parts of names.
  List<OrderSummary> _narrow(List<OrderSummary> from, ShopRequest r) {
    var found = from;
    if (r.words.isNotEmpty) {
      final fits = {
        for (final o in from)
          o.customer.name: NameSound.match(r.words, o.customer.name),
      };
      final best = fits.values.fold(0, (a, b) => a > b ? a : b);
      if (best == 0) return const [];
      found = [
        for (final o in from)
          if (fits[o.customer.name] == best) o,
      ];
    }
    if (r.garment case final g?) {
      final same = [
        for (final o in found)
          if (o.garment.code == g) o,
      ];
      if (same.isNotEmpty) found = same;
    }
    if (r.date case final d? when r.kind != RequestKind.changeDate) {
      final same = [
        for (final o in found)
          if (o.deliveryDate == d) o,
      ];
      if (same.isNotEmpty) found = same;
    }
    return found;
  }

  Future<void> _list(
    ShopRequest asked,
    Msg title,
    List<OrderSummary> list, {
    String? extra,
    bool money = false,
  }) {
    request = asked;
    final names = [
      for (final o in list.take(5))
        money ? '${_name(o)}, ${_owes(o)}' : _name(o),
    ];
    return _show(
      Msg.build(
        (l) => list.isEmpty
            ? '${title.of(l)}: ${T.nothingHere.of(l)}'
            : '${title.of(l)}: ${list.length}',
      ),
      list,
      say: [?extra, ...names].join('. '),
    );
  }

  Future<void> _show(Msg title, List<OrderSummary> list, {String say = ''}) {
    step = AssistantStep.answer;
    shown = list;
    unclearCount = 0;
    return ask(title, say: '${tr(title)}. $say', listen: false);
  }

  String _owes(OrderSummary o) => switch (o.balance) {
    null => tr(T.noPriceYet),
    0 => tr(T.allPaid),
    final b => '${tr(T.balanceLabel)}, ${spoken.rupees(b)}',
  };

  String _about(OrderSummary o) => [
    _name(o),
    '${tr(T.delivery)}, ${spoken.date(o.deliveryDate)}',
    tr(T.status(o.status)),
    if (o.balance != null) _owes(o),
  ].join('. ');

  Future<void> choose(OrderSummary o) async {
    final mine = ++turn;
    final d = await orders.details(o.id);
    if (mine != turn || d == null) return;
    details = d;
    shown = [o];
    final kind = request!.kind!;
    switch (kind) {
      case RequestKind.find:
        return _show(Msg.same(o.customer.name), [o], say: _about(o));
      case RequestKind.balance:
        return _show(
          Msg.build((l) => '${o.customer.name} – ${T.money.of(l)}'),
          [o],
          say: _owes(o),
        );
      case RequestKind.measures:
        return _show(
          Msg.build((l) => '${o.customer.name} – ${T.measuresLabel.of(l)}'),
          [o],
          say: [
            o.title.of(lang),
            for (final f in o.garment.fields)
              if (d.values[f.code] case final v?)
                '${f.name(lang)}, ${spoken.measurement(v.eighths)}',
          ].join('. '),
        );
      case RequestKind.changeDate:
        quiet();
        return onChangeDate(o, _heardText);
      case RequestKind.pay when request!.rupees! > o.balance!:
        return _show(T.moreThanBalance, [o], say: _owes(o));
      case _:
        step = AssistantStep.confirm;
        unclearCount = 0;
        final question = switch (kind) {
          RequestKind.delete => T.deleteOrderQuestion,
          RequestKind.pay => T.askPaid(
            request!.rupees!,
            request!.byUpi ? T.upi : T.cash,
          ),
          _ => T.askStatus(newStatus!),
        };
        return ask(question, say: '${_name(o)}. ${tr(question)}');
    }
  }

  OrderStatus? get newStatus => switch (request?.kind) {
    RequestKind.markStitching => OrderStatus.stitching,
    RequestKind.markReady => OrderStatus.ready,
    RequestKind.markDelivered => OrderStatus.delivered,
    _ => null,
  };

  Future<void> approve() async {
    if (saving || step != AssistantStep.confirm) return;
    turn++;
    saving = true;
    changed();
    final o = details!.summary;
    final r = request!;
    try {
      switch (r.kind!) {
        case RequestKind.delete:
          await removeFiles(await orders.delete(o.id));
        case RequestKind.pay:
          await orders.addPayment(
            o.id,
            r.rupees!,
            r.byUpi ? PayMethod.upi : PayMethod.cash,
            today,
          );
        case _:
          await orders.setStatus(o.id, newStatus!);
      }
    } on Object catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
      saving = false;
      return ask(prompt, say: '', problem: T.saveFailed, listen: false);
    }
    saving = false;
    onSaved?.call();
    if (isDisposed) return;
    if (r.kind == RequestKind.delete) {
      details = null;
      return _show(T.deleted, const []);
    }
    details = await orders.details(o.id);
    if (isDisposed) return;
    final now = details!.summary;
    tellCustomer = r.kind == RequestKind.markReady;
    return _show(
      r.kind == RequestKind.pay ? T.moneySaved : T.status(now.status),
      [now],
      say: r.kind == RequestKind.pay ? _owes(now) : _name(now),
    );
  }

  /// False when the page should close.
  bool goBack() {
    if (step == AssistantStep.ask) return false;
    unawaited(askAgain());
    return true;
  }

  /// Whether a sentence said where a new customer's name was expected is
  /// really a question about the book, or asks to delete something.
  static bool isMeant(
    String text, {
    required PhraseDictionary garments,
    required OrderSentence sentence,
    required CalendarDate today,
  }) {
    if (sentence.hasMeasures ||
        sentence.mobile != null ||
        sentence.price != null ||
        sentence.advance != null ||
        Tokenizer.tokens(text).length < 2) {
      return false;
    }
    final r = ShopRequest.parse(text, garments: garments, today: today);
    return r.kind == RequestKind.delete ||
        r.asks &&
            r.kind != null &&
            r.kind != RequestKind.newOrder &&
            r.kind != RequestKind.changeDate;
  }
}
