import 'dart:async';

import 'package:flutter/material.dart';

import '../nfc/sticker.dart';
import '../nfc/stickers.dart';
import 'theme.dart';

/// For the family: pick a card, hold the phone to a sticker, and that
/// sticker ticks that card from then on. Writing over an old sticker works.
class StickerSection extends StatefulWidget {
  const StickerSection({super.key, required this.stickers});

  final Stickers stickers;

  @override
  State<StickerSection> createState() => _StickerSectionState();
}

class _StickerSectionState extends State<StickerSection> {
  NfcStatus? _status;
  String _card = 'medicine';
  var _waiting = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    unawaited(_check());
  }

  @override
  void dispose() {
    unawaited(widget.stickers.cancelWrite());
    super.dispose();
  }

  Future<void> _check() async {
    final status = await widget.stickers.status();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _write() async {
    setState(() {
      _waiting = true;
      _message = 'Hold the top of the phone on the sticker.';
    });
    final card = _card;
    final result = await widget.stickers.write(card);
    if (!mounted) return;
    setState(() {
      _waiting = false;
      _message = switch (result) {
        StickerWrite.written =>
          'Done. That sticker now ticks ${cardIcons[card]} $card.',
        StickerWrite.locked =>
          "That sticker is locked, so it can't be changed. Try another.",
        StickerWrite.tooSmall => 'That sticker is too small. Try another.',
        StickerWrite.failed =>
          "Couldn't write that sticker. Hold still and try again.",
        StickerWrite.cancelled => '',
      };
    });
  }

  Future<void> _cancel() async {
    await widget.stickers.cancelWrite();
  }

  @override
  Widget build(BuildContext context) {
    final children = switch (_status) {
      null => [const Text('Checking for NFC…')],
      NfcStatus.missing => [
        const Text(
          "This phone can't read stickers. Everything else works as normal.",
          key: Key('nfc-missing'),
        ),
      ],
      NfcStatus.off => [
        const Text(
          'NFC is off, so stickers do nothing. Switch it on in the phone\'s '
          'settings, then come back here.',
          key: Key('nfc-off'),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _check,
            child: const Text('Check again'),
          ),
        ),
      ],
      NfcStatus.ready => [
        const Text(
          'Put a sticker where the thing happens, like the pill box or the '
          'kettle. Tapping the phone on it ticks that card.',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final MapEntry(key: card, value: icon) in cardIcons.entries)
              ChoiceChip(
                key: Key('sticker-$card'),
                label: Text('$icon $card'),
                selected: _card == card,
                onSelected: _waiting
                    ? null
                    : (_) => setState(() => _card = card),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton(
              key: const Key('write-sticker'),
              onPressed: _waiting ? null : _write,
              child: const Text('Make a sticker'),
            ),
            if (_waiting)
              TextButton(onPressed: _cancel, child: const Text('Stop')),
          ],
        ),
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Label('Stickers'),
        ...children,
        if (_message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _message,
              key: const Key('sticker-message'),
              style: const TextStyle(color: Calm.ink, fontSize: 17),
            ),
          ),
      ],
    );
  }
}
