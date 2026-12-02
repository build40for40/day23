import 'dart:async';

import 'package:flutter/material.dart';

import '../nfc/sticker.dart';
import '../nfc/stickers.dart';
import '../services.dart';
import 'theme.dart';

/// The cog's way into the stickers screen.
class StickersEntry extends StatelessWidget {
  const StickersEntry({super.key, required this.controller});

  final ListController controller;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: SizedBox(
      height: 56,
      child: FilledButton.tonal(
        key: const Key('open-stickers'),
        onPressed: () {
          final navigator = Navigator.of(context);
          navigator.pop();
          navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => StickersScreen(controller: controller),
            ),
          );
        },
        child: const Text('Stickers: make one, check one'),
      ),
    ),
  );
}

const _big = Size(88, 48);

String _named(String card) => cardNames[card]!.toLowerCase();

/// For the family: which cards have stickers, making one, and checking
/// what a sticker ticks. While it's open a tap never ticks anything.
class StickersScreen extends StatefulWidget {
  const StickersScreen({super.key, required this.controller});

  final ListController controller;

  @override
  State<StickersScreen> createState() => _StickersScreenState();
}

class _StickersScreenState extends State<StickersScreen> {
  NfcStatus? _status;
  StreamSubscription<StickerSeen>? _seen;
  String? _making;
  ({String tagId, String to})? _offer;
  String _message = '';

  ListController get _c => widget.controller;
  Stickers get _stickers => _c.services.stickers;

  @override
  void initState() {
    super.initState();
    _c.checkingStickers = true;
    _seen = _stickers.seen.listen(_check);
    unawaited(_checkNfc());
  }

  @override
  void dispose() {
    _c.checkingStickers = false;
    unawaited(_seen?.cancel());
    unawaited(_stickers.cancelWrite());
    super.dispose();
  }

  Future<void> _checkNfc() async {
    final status = await _stickers.status();
    if (!mounted) return;
    setState(() => _status = status);
    if (status == NfcStatus.ready) await _stickers.start();
  }

  Future<void> _remember(String? tagId, String? card) async {
    if (tagId == null) return;
    await _c.services.store.rememberSticker(tagId, card, _c.now);
  }

  Future<void> _check(StickerSeen seen) async {
    await _remember(seen.tagId, seen.card);
    if (!mounted) return;
    final card = seen.card;
    setState(() {
      _offer = null;
      _message = card != null
          ? 'This one ticks ${_named(card)}.'
          : seen.blank
          ? 'This one is blank.'
          : 'Not one of ours.';
    });
  }

  Future<void> _make(String card, {String? replacing}) async {
    setState(() {
      _making = card;
      _offer = null;
      _message = replacing == null
          ? 'Hold the phone on the sticker for ${_named(card)}.'
          : 'Hold the phone on it again to change it.';
    });
    final result = await _stickers.write(card, replacing: replacing);
    if (const {
      StickerWrite.written,
      StickerWrite.same,
      StickerWrite.holdsOther,
      StickerWrite.locked,
      StickerWrite.tooSmall,
    }.contains(result.outcome)) {
      await _remember(result.tagId, result.card);
    }
    if (!mounted) return;
    final tagId = result.tagId;
    setState(() {
      _making = null;
      _offer = result.outcome == StickerWrite.holdsOther && tagId != null
          ? (tagId: tagId, to: card)
          : null;
      _message = switch (result.outcome) {
        StickerWrite.written => 'Done. This one now ticks ${_named(card)}.',
        StickerWrite.same => 'This one already ticks ${_named(card)}.',
        StickerWrite.holdsOther =>
          'This one ticks ${_named(result.card!)}. '
              'Change it to ${_named(card)}?',
        StickerWrite.locked =>
          "That sticker is locked, so it can't be changed. Try another.",
        StickerWrite.tooSmall => 'That sticker is too small. Try another.',
        StickerWrite.failed =>
          "Couldn't write that sticker. Hold still and try again.",
        StickerWrite.cancelled => '',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ready = _status == NfcStatus.ready;
    final known = _c.services.store.stickers.values;
    final offer = _offer;
    final notice = switch (_status) {
      null => 'Checking for NFC…',
      NfcStatus.missing =>
        "This phone can't read stickers. Everything else works as normal.",
      NfcStatus.off =>
        "NFC is off, so stickers do nothing. Switch it on in the phone's "
            'settings, then come back here.',
      NfcStatus.ready => _message,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Stickers')),
      backgroundColor: Calm.paper,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Stick one where the thing happens, like the pill box. '
                    'Tapping the phone on it ticks that off. Here, a tap only '
                    'checks it.',
                    style: text.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Container(
                    key: const Key('sticker-status'),
                    constraints: const BoxConstraints(minHeight: 72),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Calm.card,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notice.isEmpty
                              ? 'Tap a sticker to check it.'
                              : notice,
                          key: const Key('sticker-message'),
                          style: text.bodyLarge,
                        ),
                        if (_making != null)
                          TextButton(
                            key: const Key('stop-sticker'),
                            style: TextButton.styleFrom(minimumSize: _big),
                            onPressed: _stickers.cancelWrite,
                            child: const Text('Stop'),
                          ),
                        if (offer != null)
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton(
                                key: const Key('change-sticker'),
                                style: FilledButton.styleFrom(
                                  minimumSize: _big,
                                ),
                                onPressed: () =>
                                    _make(offer.to, replacing: offer.tagId),
                                child: const Text('Change it'),
                              ),
                              TextButton(
                                key: const Key('keep-sticker'),
                                style: TextButton.styleFrom(minimumSize: _big),
                                onPressed: () => setState(() {
                                  _offer = null;
                                  _message = 'Left as it was.';
                                }),
                                child: const Text('Leave it'),
                              ),
                            ],
                          ),
                        if (_status == NfcStatus.off)
                          TextButton(
                            style: TextButton.styleFrom(minimumSize: _big),
                            onPressed: _checkNfc,
                            child: const Text('Check again'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                children: [
                  for (final card in cardNames.keys)
                    _CardRow(
                      card: card,
                      count: known.where((s) => s.card == card).length,
                      onMake: ready && _making == null
                          ? () => _make(card)
                          : null,
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'The counts are the stickers this phone has made or '
                    'checked.',
                    style: text.bodyMedium?.copyWith(color: Calm.soft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow({
    required this.card,
    required this.count,
    required this.onMake,
  });

  final String card;
  final int count;
  final VoidCallback? onMake;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Brand.tealMist,
              shape: BoxShape.circle,
            ),
            child: cardGlyph(card, size: 24, color: Brand.deepTeal),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cardNames[card]!,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Calm.ink,
                ),
              ),
              Text(
                switch (count) {
                  0 => 'No sticker yet',
                  1 => '1 sticker',
                  _ => '$count stickers',
                },
                key: Key('count-$card'),
                style: const TextStyle(fontSize: 16, color: Calm.soft),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 48,
          child: FilledButton.tonal(
            key: Key('make-$card'),
            onPressed: onMake,
            child: const Text('Make one'),
          ),
        ),
      ],
    ),
  );
}
