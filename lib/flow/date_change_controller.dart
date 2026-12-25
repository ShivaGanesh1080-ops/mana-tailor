import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../core/calendar_date.dart';
import '../core/voice/answer_parser.dart';
import '../core/voice/date_parser.dart';
import '../core/voice/phrase_dictionary.dart';
import '../core/voice/tokenizer.dart';
import '../data/models.dart';
import '../data/repositories/repositories.dart';
import '../l10n/texts.dart';
import '../services/voice.dart';
import 'conversation.dart';

enum DateChangeStep { say, choose, date, confirm, done, nothingOpen }

/// What one sentence such as "లక్ష్మి బ్లౌజ్ ఈరోజు అవ్వలేదు, రేపు ఇస్తాం" says.
class DateSentence {
  const DateSentence({
    this.dates = const [],
    this.garment,
    this.dueToday = false,
    this.dateProblem,
    this.rest = const [],
  });
  final List<CalendarDate> dates;
  final String? garment;

  /// "today … not finished": it is about something due today.
  final bool dueToday;
  final DateProblem? dateProblem;

  /// Words with no known meaning here: usually the customer's name.
  final List<String> rest;

  static DateSentence parse(
    String text, {
    required PhraseDictionary garments,
    required CalendarDate today,
  }) {
    final t = Tokenizer.tokens(text);
    final parser = DateParser(today);
    final notDone = DateParser.saysNotDone(t);
    final found = <List<CalendarDate>>[];
    final rest = <String>[];
    final codes = <String>{};
    DateProblem? problem;
    var i = 0;
    while (i < t.length) {
      if (parser.matchAt(t, i) case final m?) {
        problem ??= m.date.problem;
        if (m.date.dates.isNotEmpty) found.add(m.date.dates);
        i = m.end;
      } else if (garments.matchAt(t, i) case final g?) {
        codes.add(g.target);
        i = g.end;
      } else {
        if (!DateParser.isDateFiller(t[i]) &&
            !DateParser.saysNotDone([t[i]]) &&
            !_fillers.contains(t[i])) {
          rest.add(t[i]);
        }
        i++;
      }
    }
    // "Not finished today, will give tomorrow": today is not the new date.
    final aboutToday = notDone && found.any((d) => d.contains(today));
    if (aboutToday) {
      for (final (i, d) in found.indexed) {
        found[i] = [
          for (final x in d)
            if (x != today) x,
        ];
      }
      found.removeWhere((d) => d.isEmpty);
    }
    final different = {for (final d in found) d.join(): d};
    return DateSentence(
      dates: different.length == 1 ? different.values.single : const [],
      // Two different dates are not clear enough to pick one.
      dateProblem: different.length > 1 ? DateProblem.notUnderstood : problem,
      garment: codes.length == 1 ? codes.single : null,
      dueToday: aboutToday,
      rest: rest,
    );
  }

  static final _fillers = Tokenizer.words(const {
    'తేదీ', 'తేది', 'డేట్', 'మార్చు', 'మార్చండి', 'మార్చాలి', 'ఆర్డర్', //
    'వాళ్ళ', 'వాళ్ల', 'వాళ్ళది', 'వాళ్లది', 'గారి', 'గారిది', 'గారు', 'ది',
    'కి', 'ని', 'ఇంకా', 'పని', 'date', 'change', 'order', 'the', 'to', 's',
    'will', 'give', 'is', 'was', 'for', 'it', 'on', 'finished', 'done', 'ready',
    'तारीख', 'बदलो', 'बदलिए', 'ऑर्डर', 'का', 'की', 'के', 'को', 'जी',
    'தேதி', 'மாற்று', 'மாற்றவும்', 'ஆர்டர்', 'ஓட', 'உடைய',
  });

  static const _endings = [
    '', 'కి', 'కు', 'ది', 'ని', 'గారి', 'గారిది', 'గారు', 'వాళ్ళ', 'వాళ్ల', //
    'వాళ్ళది', 'వాళ్లది', 's', 'க்கு', 'ஓட', 'வின்', 'யின்',
  ];

  /// Whether the customer's whole name was said.
  bool names(String customer) {
    final name = Tokenizer.tokens(customer);
    if (name.isEmpty) return false;
    final key = name.join();
    return [
      for (var i = 0; i + name.length <= rest.length; i++)
        rest.sublist(i, i + name.length).join(),
    ].any((w) => _endings.any((e) => w == '$key$e'));
  }
}

/// Moves one order to another day. The change is made only after it was read
/// back and approved.
class DateChangeController extends Conversation {
  DateChangeController({
    required this.orders,
    required this.garments,
    required this.now,
    required super.input,
    required super.output,
    required super.listenReadiness,
    required super.lang,
    required super.fractionStyle,
    this.dayLimit = AppConfig.defaultDayLimit,
    this.onSaved,
  });

  final OrderRepository orders;
  final PhraseDictionary garments;
  final DateTime Function() now;
  final int dayLimit;
  final VoidCallback? onSaved;

  DateChangeStep step = DateChangeStep.say;
  List<OrderSummary> open = const [];
  List<OrderSummary> candidates = const [];
  OrderSummary? order;

  /// One date waiting for "yes", or two to choose between.
  List<CalendarDate> dates = const [];
  CalendarDate? oldDate;
  bool saving = false;

  CalendarDate get today => CalendarDate.fromDateTime(now());

  @override
  List<String> get hints => switch (step) {
    DateChangeStep.confirm => const [],
    _ => {for (final o in open) o.customer.name}.toList(),
  };

  @override
  Duration get patience =>
      Duration(milliseconds: step == DateChangeStep.say ? 1800 : 1200);

  /// With [about] the order is already known; [heard] is something already
  /// said about it.
  Future<void> start({OrderSummary? about, String? heard}) async {
    open = await orders.open();
    if (isDisposed) return;
    order = about;
    if (open.isEmpty) {
      step = DateChangeStep.nothingOpen;
      return ask(T.noOpenOrders, listen: false);
    }
    if (heard != null) return _sentence(heard);
    return about == null ? _goSay() : _goDate();
  }

  Future<void> _goSay() {
    step = DateChangeStep.say;
    candidates = open;
    return ask(T.askWhichToMove);
  }

  Future<void> _goDate() {
    step = DateChangeStep.date;
    dates = const [];
    return ask(T.askNewDate, say: '${_name(order!)}. ${tr(T.askNewDate)}');
  }

  String _name(OrderSummary o) => '${o.customer.name}, ${o.garment.name(lang)}';

  @override
  Future<void> onHeard(Heard heard) async {
    final text = heard.text;
    if (step == DateChangeStep.done) return;
    if (step == DateChangeStep.confirm) {
      if (dates.length == 2) {
        final which = AnswerParser.firstOrSecond(text);
        if (which != null) return pickDate(dates[which]);
      } else {
        switch (AnswerParser.yesNo(text)) {
          case YesNo.yes:
            return approve();
          case YesNo.no:
            return _goDate();
          case null:
            break;
        }
      }
    }
    if (step == DateChangeStep.choose) {
      final which = AnswerParser.firstOrSecond(text);
      if (which != null && candidates.length == 2) {
        return chooseOrder(candidates[which]);
      }
    }
    return _sentence(text);
  }

  Future<void> _sentence(String text) {
    final s = DateSentence.parse(text, garments: garments, today: today);
    final before = (order, dates.join());
    if (s.dates.isNotEmpty) dates = s.dates;
    if (order == null) _findOrder(s);
    if (s.dateProblem case final problem?) {
      if (order != null) step = DateChangeStep.date;
      return again(switch (problem) {
        DateProblem.inPast => T.dateInPast,
        DateProblem.noSuchDate => T.noSuchDate,
        DateProblem.tooFar => T.dateTooFar,
        DateProblem.notUnderstood => T.dateMissed,
      }, question: order == null ? null : T.askNewDate);
    }
    if (before == (order, dates.join()) &&
        s.dates.isEmpty &&
        s.garment == null &&
        candidates.length != 1 &&
        !candidates.any((o) => s.names(o.customer.name))) {
      return again(T.notUnderstood);
    }
    unclearCount = 0;
    return _advance();
  }

  void _findOrder(DateSentence s) {
    // Only what was said narrows the choice. A name that is not known, or
    // nothing that points to an order, leaves it to the person.
    var found = step == DateChangeStep.choose ? candidates : open;
    final named = found.where((o) => s.names(o.customer.name)).toList();
    final unknownName = named.isEmpty && s.rest.isNotEmpty;
    if (named.isNotEmpty) found = named;
    if (s.garment != null) {
      final same = found.where((o) => o.garment.code == s.garment).toList();
      if (same.isNotEmpty) found = same;
    }
    if (s.dueToday) {
      final due = found.where((o) => o.deliveryDate == today).toList();
      if (due.isNotEmpty) found = due;
    }
    candidates = found;
    if (found.length == 1 && !unknownName) order = found.single;
  }

  Future<void> _advance() {
    if (order == null) {
      step = DateChangeStep.choose;
      return ask(
        T.whichOne,
        say: candidates.length > 4
            ? null
            : '${tr(T.whichOne)} ${candidates.map(_name).join('. ')}.',
      );
    }
    return dates.isEmpty ? _goDate() : _goConfirm();
  }

  Future<void> _goConfirm() async {
    step = DateChangeStep.confirm;
    if (dates.length == 2) {
      return ask(
        T.whichDate,
        say:
            '${_name(order!)}. '
            '${dates.map(spoken.date).join(', ${tr(T.or)} ')}. '
            '${tr(T.whichDate)}',
      );
    }
    final date = dates.single;
    if (date == order!.deliveryDate) {
      step = DateChangeStep.date;
      dates = const [];
      return ask(T.askNewDate, problem: T.sameDate);
    }
    final mine = ++turn;
    final busy = await orders.openOn(date, except: order!.id);
    if (mine != turn) return;
    final full = busy >= dayLimit ? T.dayFull(busy) : null;
    return ask(
      T.askMove,
      say:
          '${_name(order!)}. ${tr(T.newDate)}, ${spoken.date(date)}. '
          '${full == null ? '' : '${tr(full)}. '}${tr(T.askMove)}',
      heading: full,
    );
  }

  Future<void> chooseOrder(OrderSummary o) {
    order = o;
    candidates = [o];
    return _advance();
  }

  Future<void> pickDate(CalendarDate date) {
    dates = [date];
    return _advance();
  }

  Future<void> askDateAgain() => _goDate();

  Future<void> approve() async {
    if (saving || dates.length != 1) return;
    turn++;
    saving = true;
    changed();
    final o = order!;
    final date = dates.single;
    try {
      await orders.changeDate(o.id, date);
    } on Object catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
      saving = false;
      return ask(T.askMove, say: '', problem: T.saveFailed, listen: false);
    }
    saving = false;
    oldDate = o.deliveryDate;
    step = DateChangeStep.done;
    onSaved?.call();
    return ask(
      T.dateChanged,
      say: '${tr(T.dateChanged)}. ${_name(o)}, ${spoken.date(date)}.',
      listen: false,
    );
  }

  /// False when the page should close.
  bool goBack() {
    if (step == DateChangeStep.confirm || step == DateChangeStep.date) {
      if (candidates.isEmpty) return false; // opened for one order
      order = null;
      dates = const [];
      unawaited(_goSay());
      return true;
    }
    if (step == DateChangeStep.choose) {
      dates = const [];
      unawaited(_goSay());
      return true;
    }
    return false;
  }
}
