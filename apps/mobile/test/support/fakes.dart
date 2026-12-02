import 'dart:async';
import 'dart:convert';

import 'package:day23/api/api_client.dart';
import 'package:day23/escalation/alerts.dart';
import 'package:day23/escalation/escalation.dart';
import 'package:day23/list/day_list.dart';
import 'package:day23/list/list_store.dart';
import 'package:day23/nfc/stickers.dart';
import 'package:day23/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A made-up day. Nobody real takes these tablets.
Today fakeDay({String date = '2026-12-02', Set<String> done = const {}}) {
  Item item(String id, String time, String title, String card, String kind) =>
      Item(
        id: id,
        title: title,
        card: card,
        kind: kind,
        icon: '•',
        time: time,
        note: id == 'tablets' ? 'The blue box by the kettle' : null,
        done: done.contains(id),
        doneAt: done.contains(id) ? DateTime.utc(2026, 12, 2, 8, 5) : null,
        doneBy: done.contains(id) ? 'button' : null,
      );
  return Today(
    date: date,
    items: [
      item('tablets', '08:00', 'Morning tablets', 'medicine', 'medicine'),
      item('breakfast', '08:30', 'Breakfast', 'food', 'meal'),
      item('walk', '15:00', 'Short walk', 'walk', 'task'),
    ],
  );
}

/// The Worker, faked: one list kept in memory, ticked by card the way the
/// real one does. [down] makes every request fail like no signal.
class FakeWorker {
  FakeWorker({Today? day, this.listId = 'fake-list-0123456789'})
    : day = day ?? fakeDay();

  final String listId;
  Today day;
  var down = false;
  final requests = <String>[];

  /// The body of every tap the Worker heard.
  final taps = <Map<String, Object?>>[];

  ApiClient get api => ApiClient(
    base: Uri.parse('https://build40for40.com/day23/api/v1'),
    client: MockClient(_handle),
  );

  Future<http.Response> _handle(http.Request request) async {
    if (down) throw http.ClientException('No signal');
    final path = request.url.path.split('/api/v1').last;
    requests.add('${request.method} $path');
    if (request.method == 'POST' && path == '/lists') {
      return _json({'id': listId, ...day.toJson()}, 201);
    }
    if (!'$path/'.startsWith('/lists/$listId/')) {
      return _json({'error': 'not_found'}, 404);
    }
    if (path.endsWith('/tap')) {
      final body = (jsonDecode(request.body) as Map).cast<String, Object?>();
      taps.add(body);
      final by = body['by']! as String;
      for (final item in day.items) {
        final wanted = body['id'] == null
            ? !item.done && item.card == body['card']
            : item.id == body['id'];
        if (wanted) {
          if (!item.done) {
            day = day.ticking(item.id, DateTime.utc(2026, 12, 2, 9), by: by);
          }
          break;
        }
      }
      return _json({'ticked': null, 'next': day.next?.toJson()});
    }
    if (request.method == 'PUT') {
      final items = (jsonDecode(request.body) as Map)['items'] as List;
      final ticked = {
        for (final item in day.items)
          if (item.done) item.id: item,
      };
      day = Today(
        date: day.date,
        items: [
          for (final (i, raw as Map<String, Object?>) in items.indexed)
            ticked[raw['id']] ??
                Item.fromJson({'id': 'new$i', 'icon': '•', ...raw}),
        ]..sort((a, b) => a.time.compareTo(b.time)),
      );
      return _json(day.toJson());
    }
    if (request.method == 'PATCH') {
      final id = path.split('/').last;
      final done = (jsonDecode(request.body) as Map)['done'] as bool;
      final item = day.items.firstWhere((item) => item.id == id);
      if (done && item.card == 'medicine') {
        return _json({'error': 'medicine_needs_tap'}, 409);
      }
      day = Today(
        date: day.date,
        items: [
          for (final item in day.items)
            if (item.id != id)
              item
            else if (done)
              Item.fromJson({
                ...item.toJson(),
                'done': true,
                'doneAt': '2026-12-02T09:00:00.000Z',
                'doneBy': 'family',
              })
            else
              item.cleared(),
        ],
      );
      return _json(day.toJson());
    }
    return _json(day.toJson());
  }

  http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

/// Records what would have been scheduled instead of touching the phone.
class FakeEscalation implements Escalation {
  final scheduled = <PlannedAlert>[];
  final fired = <PlannedAlert>[];

  /// What the notification that stays up says.
  PlannedAlert? nextUp;

  /// How far ahead of the phone's clock the last schedule was made.
  var skew = Duration.zero;
  var permissionsAsked = 0;
  final _taps = StreamController<AlertPayload>.broadcast();

  @override
  Future<void> requestPermissions() async => permissionsAsked++;

  @override
  Future<void> schedule(
    Today today, {
    required DateTime now,
    Duration skew = Duration.zero,
  }) async {
    this.skew = skew;
    scheduled
      ..clear()
      ..addAll(alertsFor(today, now));
    nextUp = nextUpFor(today, now);
  }

  @override
  Future<void> cancelAll() async {
    scheduled.clear();
    nextUp = null;
  }

  @override
  Future<void> fireNow(PlannedAlert alert) async => fired.add(alert);

  @override
  Future<int> pendingCount() async => scheduled.length;

  @override
  Stream<AlertPayload> get taps => _taps.stream;
}

/// NFC, faked. [tap] is the phone touching one of our stickers, [touch]
/// any tag by id, and [tags] is what each fake sticker holds. A write meets
/// the sticker [nextTag].
class FakeStickers implements Stickers {
  FakeStickers({this.nfc = NfcStatus.ready});

  NfcStatus nfc;
  final writes = <String>[];
  final tags = <String, String?>{};
  var nextTag = 'sticker-1';
  final _seen = StreamController<StickerSeen>.broadcast();

  void tap(String card) => _seen.add(StickerSeen(card: card));

  /// [tagId] touched, holding whatever [tags] says. Unknown ids are foreign.
  void touch(String tagId) => _seen.add(
    StickerSeen(
      tagId: tagId,
      card: tags[tagId],
      blank: tags.containsKey(tagId) && tags[tagId] == null,
    ),
  );

  @override
  Future<NfcStatus> status() async => nfc;

  @override
  Stream<StickerSeen> get seen => _seen.stream;

  @override
  Future<void> start() async {}

  @override
  Future<StickerWritten> write(String card, {String? replacing}) async {
    final id = nextTag;
    final current = tags[id];
    if (current == card) {
      return (outcome: StickerWrite.same, tagId: id, card: card);
    }
    if (current != null && replacing != id) {
      return (outcome: StickerWrite.holdsOther, tagId: id, card: current);
    }
    tags[id] = card;
    writes.add(card);
    return (outcome: StickerWrite.written, tagId: id, card: card);
  }

  @override
  Future<void> cancelWrite() async {}
}

/// A controller with fakes everywhere, its clock at [now]: 07:00 UK time
/// on the made-up day unless told otherwise.
Future<ListController> fakeController({
  FakeWorker? worker,
  FakeEscalation? escalation,
  FakeStickers? stickers,
  JsonFile? file,
  DateTime? now,
  DateTime Function()? clock,
  bool askPermissions = true,
}) async {
  final store = ListStore(file ?? MemoryJsonFile());
  await store.load();
  final fixed = now ?? DateTime.utc(2026, 12, 2, 7);
  return ListController(
    Services(
      store: store,
      api: (worker ?? FakeWorker()).api,
      escalation: escalation ?? FakeEscalation(),
      stickers: stickers ?? FakeStickers(),
      clock: clock ?? () => fixed,
    ),
    askPermissions: askPermissions,
  );
}
