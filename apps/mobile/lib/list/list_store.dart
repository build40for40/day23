import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'day_list.dart';

/// Where the store's JSON lives: a file on the phone, or memory in tests.
abstract interface class JsonFile {
  Future<String?> read();
  Future<void> write(String contents);
}

class AppJsonFile implements JsonFile {
  AppJsonFile({this.name = 'day23.json'});

  final String name;

  Future<File> get _file async =>
      File('${(await getApplicationSupportDirectory()).path}/$name');

  @override
  Future<String?> read() async {
    final file = await _file;
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String contents) async {
    final file = await _file;
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(contents, flush: true);
    await temp.rename(file.path);
  }
}

class MemoryJsonFile implements JsonFile {
  MemoryJsonFile([this.contents]);

  String? contents;

  @override
  Future<String?> read() async => contents;

  @override
  Future<void> write(String contents) async => this.contents = contents;
}

/// A tick the Worker hasn't heard about yet.
class PendingTap {
  const PendingTap(this.card, this.date, {this.itemId, this.by = 'button'});

  factory PendingTap.fromJson(Map<String, Object?> json) => PendingTap(
    json['card']! as String,
    json['date']! as String,
    itemId: json['id'] as String?,
    by: json['by'] as String? ?? 'button',
  );

  final String card;

  /// The UK date it was ticked on.
  final String date;

  /// Null in ticks queued before the app sent which item it meant.
  final String? itemId;

  /// `button` for Done, `tap` for a sticker.
  final String by;

  Map<String, Object?> toJson() => {
    'card': card,
    'date': date,
    'id': itemId,
    'by': by,
  };
}

/// A sticker this phone has written or checked, and the card it ticks.
class KnownSticker {
  const KnownSticker(this.card, this.at);

  factory KnownSticker.fromJson(Map<String, Object?> json) => KnownSticker(
    json['card']! as String,
    DateTime.parse(json['at']! as String),
  );

  final String card;

  /// When it was last written or checked.
  final DateTime at;

  Map<String, Object?> toJson() => {
    'card': card,
    'at': at.toUtc().toIso8601String(),
  };
}

/// Everything the app keeps: which list it follows, the last day it
/// fetched, the ticks still to send and the stickers it knows. No
/// accounts.
class ListStore {
  ListStore(this._file);

  final JsonFile _file;

  String? listId;
  Today? today;
  List<PendingTap> pending = [];

  /// How far the test panel has moved the app's clock ahead of the phone's.
  Duration clockSkew = Duration.zero;

  /// By tag id. Only what this phone has seen: a sticker written by
  /// another phone isn't here until it's checked on this one.
  Map<String, KnownSticker> stickers = {};

  Future<void> load() async {
    Map<String, Object?> json = const {};
    try {
      final raw = await _file.read();
      if (raw != null) json = jsonDecode(raw) as Map<String, Object?>;
      listId = json['list_id'] as String?;
      clockSkew = Duration(milliseconds: json['clock_skew_ms'] as int? ?? 0);
      final saved = json['today'];
      today = saved is Map<String, Object?> ? Today.fromJson(saved) : null;
      pending = [
        for (final tap in json['pending'] as List? ?? const [])
          PendingTap.fromJson(tap as Map<String, Object?>),
      ];
    } on Object {
      today = null;
      pending = [];
    }
    try {
      stickers = {
        for (final MapEntry(:key, :value)
            in (json['stickers'] as Map? ?? const {}).entries)
          key as String: KnownSticker.fromJson(value as Map<String, Object?>),
      };
    } on Object {
      stickers = {};
    }
  }

  Future<void> save() => _file.write(
    jsonEncode({
      'list_id': listId,
      'clock_skew_ms': clockSkew.inMilliseconds,
      'today': today?.toJson(),
      'pending': [for (final tap in pending) tap.toJson()],
      'stickers': {
        for (final MapEntry(:key, :value) in stickers.entries)
          key: value.toJson(),
      },
    }),
  );

  Future<void> setClockSkew(Duration skew) async {
    clockSkew = skew;
    await save();
  }

  /// Follows [id] from now on, starting from [fetched].
  Future<void> useList(String id, Today fetched) async {
    listId = id;
    today = fetched;
    pending = [];
    await save();
  }

  Future<void> setToday(Today fetched) async {
    today = fetched;
    await save();
  }

  Future<void> addPending(PendingTap tap) async {
    pending = [...pending, tap];
    await save();
  }

  Future<void> dropPending() async {
    pending = pending.sublist(1);
    await save();
  }

  /// What the sticker [tagId] ticks now, or null to forget it because it's
  /// blank or not one of ours any more.
  Future<void> rememberSticker(String tagId, String? card, DateTime at) async {
    stickers = {...stickers}..remove(tagId);
    if (card != null) stickers[tagId] = KnownSticker(card, at);
    await save();
  }
}
