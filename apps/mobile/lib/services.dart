import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api/api_client.dart';
import 'escalation/escalation.dart';
import 'list/day_list.dart';
import 'list/list_store.dart';
import 'list/uk_time.dart';
import 'nfc/stickers.dart';
import 'nfc/tap_decision.dart';

/// How long the line under the button stays after a sticker tap.
const noticeFor = Duration(seconds: 8);

/// Everything the screens need, swapped for fakes in tests.
class Services {
  Services({
    required this.store,
    required this.api,
    required this.escalation,
    this.stickers = const NoStickers(),
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  final ListStore store;
  final ApiClient api;
  final Escalation escalation;
  final Stickers stickers;
  final DateTime Function() clock;
}

/// The app's state: the day's list as last fetched, what's next on it, and
/// the moves they can make: Done, or tapping the phone on a sticker.
class ListController extends ChangeNotifier {
  /// [askPermissions] is false where there's no screen to ask on, like Done
  /// pressed on a notification.
  ListController(this.services, {bool askPermissions = true})
    : _askedPermissions = !askPermissions;

  final Services services;

  /// The last try to reach the Worker failed.
  bool offline = false;

  /// The Worker doesn't know this list.
  bool missing = false;

  /// A sticker tap that wasn't sure which thing it meant, waiting for Yes
  /// or Not yet.
  Item? asking;

  /// A short line after a sticker tap: what it ticked, or that it had
  /// nothing to tick.
  String? notice;

  /// While the family has the stickers screen open, a tap only says what
  /// the sticker is, and ticks and asks nothing.
  var checkingStickers = false;

  var _syncing = false;
  var _again = false;
  bool _askedPermissions;
  LastTick? _lastTick;
  Timer? _noticeTimer;

  ListStore get _store => services.store;

  /// The app's clock: the phone's, moved ahead by whatever the test panel
  /// has added.
  DateTime get now => services.clock().add(clockSkew);

  Duration get clockSkew => _store.clockSkew;

  String? get listId => _store.listId;

  /// The list for the UK day it is now. Null until one has been fetched.
  Today? get today => _store.today?.onDate(ukDate(now));

  Item? get next => today?.next;

  /// Sends any Done presses the Worker hasn't heard, fetches the list (or
  /// starts one on a first launch) and books the reminders again. Offline,
  /// the last list fetched carries on.
  Future<void> refresh() async {
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _again = false;
        await _sync();
      } while (_again);
    } finally {
      _syncing = false;
    }
    await reschedule();
    notifyListeners();
  }

  Future<void> _sync() async {
    await _store.load();
    try {
      final id = listId;
      if (id == null) {
        final created = await services.api.createList();
        await _store.useList(created.id, created.today);
      } else {
        await _sendPending(id);
        final fetched = await services.api.today(id);
        if (_store.pending.isEmpty) await _store.setToday(fetched);
      }
      offline = false;
      missing = false;
    } on ApiException catch (e) {
      offline = e.offline;
      missing = e.status == 404;
    }
    if (today != null && !_askedPermissions) {
      _askedPermissions = true;
      await services.escalation.requestPermissions();
    }
  }

  Future<void> _sendPending(String id) async {
    while (_store.pending.isNotEmpty) {
      final tap = _store.pending.first;
      if (tap.date == ukDate(now)) {
        try {
          await services.api.tap(id, tap.card, itemId: tap.itemId, by: tap.by);
        } on ApiException catch (e) {
          if (e.offline) rethrow;
        }
      }
      await _store.dropPending();
    }
  }

  /// Ticks what's showing, or the item with [itemId] when it isn't done
  /// yet, like Done on a reminder.
  Future<void> done({String? itemId}) async {
    final list = today;
    final item = itemId == null
        ? list?.next
        : list?.items.where((i) => i.id == itemId && !i.done).firstOrNull;
    if (item != null) await _tick(item, by: 'button');
  }

  /// The phone touched a sticker.
  Future<void> stickerSeen(StickerSeen seen) async {
    final card = seen.card;
    if (!checkingStickers && card != null) await sticker(card);
  }

  /// The phone was tapped on the sticker for [card].
  Future<void> sticker(String card) async {
    final list = today;
    if (list == null) return;
    switch (decideTap(list.items, card, now, lastTick: _lastTick)) {
      case Repeat():
        return;
      case NothingToDo():
        asking = null;
        _say('Nothing to tick for that one.');
      case AskAbout(:final item):
        asking = item;
        _say(null);
      case TickNow(:final item):
        asking = null;
        await _tick(item, by: 'tap');
    }
  }

  /// Yes, they did what the sticker tap asked about.
  Future<void> yes() async {
    final asked = asking;
    asking = null;
    final item = today?.items.where((i) => i.id == asked?.id).firstOrNull;
    if (item == null || item.done) {
      notifyListeners();
    } else {
      await _tick(item, by: 'tap');
    }
  }

  /// Not yet: back to the one thing, with nothing ticked.
  void notYet() {
    asking = null;
    notifyListeners();
  }

  /// It counts on the phone straight away, and reaches the Worker now or
  /// whenever there's signal again.
  Future<void> _tick(Item item, {required String by}) async {
    final list = today!;
    await _store.setToday(list.ticking(item.id, now, by: by));
    await _store.addPending(
      PendingTap(item.card, list.date, itemId: item.id, by: by),
    );
    if (by == 'tap') {
      _lastTick = (card: item.card, at: now);
      _say('✓ ${item.title}');
    }
    notifyListeners();
    await refresh();
  }

  void _say(String? words) {
    _noticeTimer?.cancel();
    notice = words;
    if (words != null) {
      _noticeTimer = Timer(noticeFor, () {
        notice = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _noticeTimer?.cancel();
    super.dispose();
  }

  /// Books a reminder for everything still to come, after the list, the
  /// clock or a tick has changed.
  Future<void> reschedule() async {
    final list = today;
    if (list == null) return services.escalation.cancelAll();
    await services.escalation.schedule(list, now: now, skew: clockSkew);
  }

  /// Family: adds something to every day. Null when it worked, or the
  /// Worker's code for why not.
  Future<String?> addItem({
    required String title,
    required String time,
    required String card,
    String? note,
  }) => _family(
    (id, list) => services.api.replace(id, [
      for (final item in list.items) item.toDraft(),
      {'title': title, 'time': time, 'card': card, 'note': note},
    ]),
  );

  /// Family: takes something off every day.
  Future<String?> removeItem(String itemId) => _family(
    (id, list) => services.api.replace(id, [
      for (final item in list.items)
        if (item.id != itemId) item.toDraft(),
    ]),
  );

  /// Family: ticks something for them, or undoes a tick.
  Future<String?> setDone(String itemId, {required bool done}) =>
      _family((id, _) => services.api.setDone(id, itemId, done: done));

  Future<String?> _family(
    Future<Today> Function(String id, Today list) change,
  ) async {
    final id = listId;
    final list = today;
    if (id == null || list == null) return 'no_list';
    try {
      await _sendPending(id);
      await _store.setToday(await change(id, list));
    } on ApiException catch (e) {
      return e.code;
    }
    await reschedule();
    notifyListeners();
    return null;
  }

  /// Setup: follows the list with [id] instead. False when it can't be
  /// fetched.
  Future<bool> useList(String id) async {
    try {
      await _store.useList(id, await services.api.today(id));
    } on ApiException {
      return false;
    }
    offline = false;
    missing = false;
    await reschedule();
    notifyListeners();
    return true;
  }

  /// Test panel: moves the app's clock to [skew] ahead of the phone's and
  /// books the reminders again to match.
  Future<void> setClockSkew(Duration skew) async {
    await _store.setClockSkew(skew.isNegative ? Duration.zero : skew);
    await reschedule();
    notifyListeners();
  }

  /// Test panel: jumps the clock so that [moment] is [lead] away.
  Future<void> jumpTo(DateTime moment, {Duration lead = Duration.zero}) =>
      setClockSkew(moment.subtract(lead).difference(services.clock()));
}
