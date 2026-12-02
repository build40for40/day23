import 'dart:convert';
import 'dart:typed_data';

import 'package:day23/nfc/sticker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ndef_record/ndef_record.dart';

void main() {
  test('a sticker holds its card as a link, then this app, and reads back', () {
    for (final card in cardIcons.keys) {
      final message = stickerMessage(card);
      final bytes = message.encode();
      expect(bytes.length, lessThan(137), reason: 'fits an NTAG213');
      expect(cardFromMessage(NdefMessage.decode(bytes)), card);

      final [link, app] = message.records;
      expect(link.typeNameFormat, TypeNameFormat.wellKnown);
      expect(ascii.decode(link.type), 'U');
      expect(link.payload.first, 0x04);
      expect(
        utf8.decode(link.payload.sublist(1)),
        'build40for40.com/day23/t/$card',
      );
      expect(app.typeNameFormat, TypeNameFormat.external);
      expect(ascii.decode(app.type), 'android.com:pkg');
      expect(ascii.decode(app.payload), 'com.build40for40.day23');
    }
  });

  test('reads the card from a link and nothing else', () {
    expect(
      cardFromUri(Uri.parse('https://build40for40.com/day23/t/water')),
      'water',
    );
    expect(
      cardFromUri(Uri.parse('https://build40for40.com/day23/t/water/')),
      'water',
    );
    for (final other in [
      'https://build40for40.com/day23/t/juggling',
      'https://build40for40.com/day23/?list=abc',
      'https://example.com/day23/t/water',
      'tel:0000',
    ]) {
      expect(cardFromUri(Uri.parse(other)), isNull, reason: other);
    }
    expect(cardFromUri(null), isNull);
  });

  test('ignores a sticker some other app wrote', () {
    final text = NdefMessage(
      records: [
        NdefRecord(
          typeNameFormat: TypeNameFormat.wellKnown,
          type: Uint8List.fromList(ascii.encode('T')),
          identifier: Uint8List(0),
          payload: Uint8List.fromList([2, ...ascii.encode('enwater')]),
        ),
      ],
    );
    expect(cardFromMessage(text), isNull);
    expect(cardFromMessage(null), isNull);
  });
}
