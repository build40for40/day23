import 'package:day23/list/uk_time.dart';
import 'package:day23/main.dart';
import 'package:day23/nfc/stickers.dart';
import 'package:day23/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  setUpAll(initUkTime);

  Future<ListController> openStickers(
    WidgetTester tester, {
    FakeWorker? worker,
    FakeStickers? stickers,
    ValueNotifier<bool>? locked,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SizedBox());
    final controller = await fakeController(
      worker: worker,
      stickers: stickers,
      now: DateTime.utc(2026, 12, 2, 8),
    );
    await tester.pumpWidget(Day23App(controller: controller, locked: locked));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('test-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('open-stickers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-stickers')));
    await tester.pumpAndSettle();
    return controller;
  }

  String message(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('sticker-message'))).data!;

  Future<void> make(WidgetTester tester, String card) async {
    await tester.ensureVisible(find.byKey(Key('make-$card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('make-$card')));
    await tester.pumpAndSettle();
  }

  testWidgets('a tap here only says what the sticker is, and ticks nothing', (
    tester,
  ) async {
    final worker = FakeWorker();
    final stickers = FakeStickers()
      ..tags.addAll({'sticker-1': 'medicine', 'sticker-2': null});
    final c = await openStickers(tester, worker: worker, stickers: stickers);

    stickers.touch('sticker-1');
    await tester.pumpAndSettle();
    expect(message(tester), 'This one ticks 💊 medicine.');
    stickers.touch('sticker-2');
    await tester.pumpAndSettle();
    expect(message(tester), 'This one is blank.');
    stickers.touch('bank-card');
    await tester.pumpAndSettle();
    expect(message(tester), 'Not one of ours.');

    expect(worker.taps, isEmpty);
    expect(c.services.store.pending, isEmpty);
    expect(c.asking, isNull);
    expect(c.next?.title, 'Morning tablets');
  });

  testWidgets('making a sticker writes it and counts it', (tester) async {
    final stickers = FakeStickers();
    final c = await openStickers(tester, stickers: stickers);
    expect(
      tester.widget<Text>(find.byKey(const Key('count-water'))).data,
      'No sticker yet',
    );

    await make(tester, 'water');

    expect(stickers.writes, ['water']);
    expect(message(tester), 'Done. This one now ticks 💧 water.');
    expect(c.services.store.stickers['sticker-1']?.card, 'water');
    expect(
      tester.widget<Text>(find.byKey(const Key('count-water'))).data,
      '1 sticker',
    );

    await make(tester, 'water');
    expect(message(tester), 'This one already ticks 💧 water.');
    expect(stickers.writes, ['water']);
  });

  testWidgets('asks before changing a sticker that ticks something else', (
    tester,
  ) async {
    final stickers = FakeStickers()..tags['sticker-1'] = 'water';
    final c = await openStickers(tester, stickers: stickers);

    await make(tester, 'medicine');
    expect(
      message(tester),
      'This one ticks 💧 water. Change it to 💊 medicine?',
    );
    expect(stickers.writes, isEmpty);
    expect(c.services.store.stickers['sticker-1']?.card, 'water');

    await tester.tap(find.byKey(const Key('keep-sticker')));
    await tester.pumpAndSettle();
    expect(stickers.tags['sticker-1'], 'water');

    await make(tester, 'medicine');
    await tester.tap(find.byKey(const Key('change-sticker')));
    await tester.pumpAndSettle();
    expect(stickers.writes, ['medicine']);
    expect(message(tester), 'Done. This one now ticks 💊 medicine.');
    expect(c.services.store.stickers['sticker-1']?.card, 'medicine');
  });

  testWidgets('checking a sticker corrects what the phone remembered', (
    tester,
  ) async {
    final stickers = FakeStickers();
    final c = await openStickers(tester, stickers: stickers);
    final at = DateTime.utc(2026, 12, 1);
    await c.services.store.rememberSticker('sticker-1', 'food', at);
    await c.services.store.rememberSticker('sticker-2', 'walk', at);

    stickers.tags['sticker-1'] = 'wash';
    stickers.touch('sticker-1');
    stickers.touch('sticker-2');
    await tester.pumpAndSettle();

    expect(c.services.store.stickers.keys, ['sticker-1']);
    expect(c.services.store.stickers['sticker-1']?.card, 'wash');
    expect(
      tester.widget<Text>(find.byKey(const Key('count-food'))).data,
      'No sticker yet',
    );
  });

  testWidgets('says plainly when NFC is off or missing', (tester) async {
    for (final (status, words) in [
      (NfcStatus.off, 'NFC is off'),
      (NfcStatus.missing, "This phone can't read stickers"),
    ]) {
      await openStickers(tester, stickers: FakeStickers(nfc: status));
      expect(message(tester), startsWith(words));
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('make-medicine')))
            .onPressed,
        isNull,
      );
    }
  });

  testWidgets('ticking comes back when the screen closes or the phone locks', (
    tester,
  ) async {
    final worker = FakeWorker();
    final stickers = FakeStickers();
    final locked = ValueNotifier(false);
    final c = await openStickers(
      tester,
      worker: worker,
      stickers: stickers,
      locked: locked,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    stickers.tap('medicine');
    await tester.pumpAndSettle();
    expect(worker.taps.single['id'], 'tablets');

    await tester.tap(find.byKey(const Key('test-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('open-stickers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-stickers')));
    await tester.pumpAndSettle();
    expect(c.checkingStickers, true);
    locked.value = true;
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sticker-status')), findsNothing);
    expect(c.checkingStickers, false);

    await tester.pump(noticeFor);
    stickers.tap('food');
    await tester.pumpAndSettle();
    expect(worker.taps.last['id'], 'breakfast');
    await tester.pump(noticeFor);
  });
}
