import 'dart:async';

import 'package:flutter/services.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager_ndef/nfc_manager_ndef.dart';

import 'sticker.dart';

export 'sticker.dart' show StickerSeen;

enum NfcStatus { ready, off, missing }

enum StickerWrite {
  written,

  /// It already ticked that card, so nothing was written.
  same,

  /// It ticks another card, and wasn't the one the family agreed to change.
  holdsOther,
  locked,
  tooSmall,
  failed,
  cancelled,
}

/// How a write went, which sticker it met, and what that sticker ticks now.
typedef StickerWritten = ({StickerWrite outcome, String? tagId, String? card});

/// The phone's NFC, as far as stickers go. Swapped for a fake in tests.
abstract interface class Stickers {
  Future<NfcStatus> status();

  /// Every sticker the phone touches: one that opened the app, and any
  /// read while it's open, blank or someone else's included.
  Stream<StickerSeen> get seen;

  /// Starts reading stickers while the app is open. Safe to call again,
  /// for example when the app comes back to the front.
  Future<void> start();

  /// Writes [card] onto the next sticker held to the phone. One that ticks
  /// another card is left as it is, unless it's [replacing].
  Future<StickerWritten> write(String card, {String? replacing});

  Future<void> cancelWrite();
}

/// A phone the app doesn't read stickers on.
class NoStickers implements Stickers {
  const NoStickers();

  @override
  Future<NfcStatus> status() async => NfcStatus.missing;

  @override
  Stream<StickerSeen> get seen => const Stream.empty();

  @override
  Future<void> start() async {}

  @override
  Future<StickerWritten> write(String card, {String? replacing}) async =>
      (outcome: StickerWrite.failed, tagId: null, card: null);

  @override
  Future<void> cancelWrite() async {}
}

/// Reader mode while the app is open, so a tap lands here without the
/// system's chooser. A tap with the app closed opens it through the
/// sticker's Android Application Record, and `MainActivity` hands over the
/// link and tag id it was opened with.
class AndroidStickers implements Stickers {
  AndroidStickers() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'link') _heard(call.arguments);
    });
  }

  static const _channel = MethodChannel('day23/stickers');

  final _seen = StreamController<StickerSeen>.broadcast();
  var _launchChecked = false;
  ({String card, String? replacing, Completer<StickerWritten> done})? _writing;

  @override
  Stream<StickerSeen> get seen => _seen.stream;

  @override
  Future<NfcStatus> status() async =>
      switch (await NfcManager.instance.checkAvailability()) {
        NfcAvailability.enabled => NfcStatus.ready,
        NfcAvailability.disabled => NfcStatus.off,
        NfcAvailability.unsupported => NfcStatus.missing,
      };

  @override
  Future<void> start() async {
    if (!_launchChecked) {
      _launchChecked = true;
      _heard(await _channel.invokeMethod<Object?>('launchLink'));
    }
    if (await status() != NfcStatus.ready) return;
    await NfcManager.instance.startSession(
      pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
      onDiscovered: _found,
    );
  }

  void _heard(Object? link) {
    if (link is! Map) return;
    final card = cardFromUri(Uri.tryParse('${link['link']}'));
    if (card != null) {
      _seen.add(StickerSeen(tagId: link['id'] as String?, card: card));
    }
  }

  Future<void> _found(NfcTag tag) async {
    final ndef = Ndef.from(tag);
    final seen = StickerSeen.holding(
      ndef?.cachedMessage,
      tagId: hexId(NfcTagAndroid.from(tag)?.id),
      canHoldOne: ndef != null || NdefFormatableAndroid.from(tag) != null,
    );
    final writing = _writing;
    if (writing == null) {
      _seen.add(seen);
      return;
    }
    _writing = null;
    writing.done.complete(await _writeTo(tag, ndef, seen, writing));
  }

  Future<StickerWritten> _writeTo(
    NfcTag tag,
    Ndef? ndef,
    StickerSeen seen,
    ({String card, String? replacing, Completer<StickerWritten> done}) writing,
  ) async {
    StickerWritten result(StickerWrite outcome, [String? card]) =>
        (outcome: outcome, tagId: seen.tagId, card: card ?? seen.card);
    if (seen.card == writing.card) return result(StickerWrite.same);
    if (seen.card != null && seen.tagId != writing.replacing) {
      return result(StickerWrite.holdsOther);
    }
    final message = stickerMessage(writing.card);
    try {
      if (ndef != null) {
        if (!ndef.isWritable) return result(StickerWrite.locked);
        if (message.byteLength > ndef.maxSize) {
          return result(StickerWrite.tooSmall);
        }
        await ndef.write(message: message);
        return result(StickerWrite.written, writing.card);
      }
      final blank = NdefFormatableAndroid.from(tag);
      if (blank == null) return result(StickerWrite.failed);
      await blank.format(message);
      return result(StickerWrite.written, writing.card);
    } on Object {
      return result(StickerWrite.failed);
    }
  }

  @override
  Future<StickerWritten> write(String card, {String? replacing}) async {
    if (await status() != NfcStatus.ready) {
      return (outcome: StickerWrite.failed, tagId: null, card: null);
    }
    await cancelWrite();
    final done = Completer<StickerWritten>();
    _writing = (card: card, replacing: replacing, done: done);
    await start();
    return done.future;
  }

  @override
  Future<void> cancelWrite() async {
    final writing = _writing;
    _writing = null;
    if (writing != null && !writing.done.isCompleted) {
      writing.done.complete((
        outcome: StickerWrite.cancelled,
        tagId: null,
        card: null,
      ));
    }
  }
}
