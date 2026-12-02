import 'dart:convert';
import 'dart:typed_data';

import 'package:ndef_record/ndef_record.dart';

/// The cards a sticker can stand for, with the icon each one shows.
const cardIcons = {
  'medicine': '💊',
  'water': '💧',
  'food': '🍽️',
  'walk': '🚶',
  'wash': '🚿',
  'dress': '👕',
  'out': '🚪',
  'other': '⭐',
};

/// What the family sees each card called.
const cardNames = {
  'medicine': 'Medicine',
  'water': 'Water',
  'food': 'Food',
  'walk': 'Walk',
  'wash': 'Wash',
  'dress': 'Get dressed',
  'out': 'Going out',
  'other': 'Other',
};

const appId = 'com.build40for40.day23';

/// What was on a sticker the phone touched: one of ours with its [card],
/// a [blank] one, or neither, which is something else entirely.
class StickerSeen {
  const StickerSeen({this.tagId, this.card, this.blank = false});

  /// Reads what a tag holds from the message the phone found on it, null
  /// when it found none. With no message, the tag is blank if it
  /// [canHoldOne], and something else (a bank card, say) if not.
  factory StickerSeen.holding(
    NdefMessage? message, {
    String? tagId,
    required bool canHoldOne,
  }) {
    final records = message?.records ?? const <NdefRecord>[];
    final empty = records.every(
      (r) => r.typeNameFormat == TypeNameFormat.empty,
    );
    return StickerSeen(
      tagId: tagId,
      card: cardFromMessage(message),
      blank: message == null ? canHoldOne : empty,
    );
  }

  /// The tag's hardware id in hex, which a sticker keeps however it's
  /// written. Null when the phone didn't say.
  final String? tagId;
  final String? card;
  final bool blank;
}

/// [bytes] as lowercase hex, the way the phone's tag ids are kept.
String? hexId(List<int>? bytes) => bytes == null || bytes.isEmpty
    ? null
    : bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

/// What a sticker for [card] links to. It holds the card only, never the
/// list: the phone knows its own list.
Uri stickerUri(String card) => Uri.https('build40for40.com', '/day23/t/$card');

/// The card a sticker's link stands for, or null for any other link.
String? cardFromUri(Uri? uri) {
  if (uri == null || !const {'https', 'http'}.contains(uri.scheme)) {
    return null;
  }
  if (!const {'build40for40.com', 'www.build40for40.com'}.contains(uri.host)) {
    return null;
  }
  final path = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (path.length != 3 || path[0] != 'day23' || path[1] != 't') return null;
  return cardIcons.containsKey(path[2]) ? path[2] : null;
}

/// The link first, so any phone can open it, then an Android Application
/// Record, so an Android phone opens this app with it instead of a browser.
NdefMessage stickerMessage(String card) => NdefMessage(
  records: [
    NdefRecord(
      typeNameFormat: TypeNameFormat.wellKnown,
      type: Uint8List.fromList([0x55]),
      identifier: Uint8List(0),
      payload: Uint8List.fromList([
        _https,
        ...utf8.encode(
          stickerUri(card).toString().substring('https://'.length),
        ),
      ]),
    ),
    NdefRecord(
      typeNameFormat: TypeNameFormat.external,
      type: Uint8List.fromList(ascii.encode('android.com:pkg')),
      identifier: Uint8List(0),
      payload: Uint8List.fromList(ascii.encode(appId)),
    ),
  ],
);

/// The card on a sticker that holds [message], or null if it isn't one of
/// ours.
String? cardFromMessage(NdefMessage? message) {
  final records = message?.records ?? const [];
  if (records.isEmpty) return null;
  final first = records.first;
  if (first.typeNameFormat != TypeNameFormat.wellKnown ||
      first.type.length != 1 ||
      first.type.single != 0x55 ||
      first.payload.isEmpty) {
    return null;
  }
  final prefix = _uriPrefixes[first.payload.first];
  if (prefix == null) return null;
  final rest = utf8.decode(first.payload.sublist(1), allowMalformed: true);
  return cardFromUri(Uri.tryParse('$prefix$rest'));
}

const _https = 0x04;

const _uriPrefixes = {
  0x00: '',
  0x01: 'http://www.',
  0x02: 'https://www.',
  0x03: 'http://',
  0x04: 'https://',
};
