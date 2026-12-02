import 'package:day23/list/uk_time.dart';
import 'package:day23/main.dart';
import 'package:day23/nfc/stickers.dart';
import 'package:day23/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(initUkTime);

  Future<ListController> open(WidgetTester tester, FakeWorker worker) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = await fakeController(worker: worker);
    await tester.pumpWidget(Day23App(controller: controller));
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('shows the next thing only, with one Done in the middle', (
    tester,
  ) async {
    await open(tester, FakeWorker());

    expect(find.text('Morning tablets'), findsOneWidget);
    expect(find.text('The blue box by the kettle'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('Breakfast'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    final done = tester.getRect(find.byKey(const Key('done')));
    expect(done.center.dx, 195);
    expect(done.height, greaterThanOrEqualTo(120));
    expect(done.left, greaterThan(40));
    expect(done.bottom, lessThan(844 - 60));
  });

  testWidgets('Done moves on to the next thing, in the same place', (
    tester,
  ) async {
    final worker = FakeWorker();
    await open(tester, worker);
    final before = tester.getRect(find.byKey(const Key('done')));

    await tester.tap(find.byKey(const Key('done')));
    await tester.pumpAndSettle();

    expect(find.text('Breakfast'), findsOneWidget);
    expect(find.text('Morning tablets'), findsNothing);
    expect(worker.day.items.first.done, true);
    expect(tester.getRect(find.byKey(const Key('done'))), before);
  });

  testWidgets('a missed thing just stays next, with no red and no counts', (
    tester,
  ) async {
    final controller = await fakeController(now: DateTime.utc(2026, 12, 2, 19));
    await tester.pumpWidget(Day23App(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Morning tablets'), findsOneWidget);
    expect(
      find.textContaining(RegExp('missed|late|overdue|[0-9] of')),
      findsNothing,
    );
  });

  testWidgets('is calm when everything is done', (tester) async {
    await open(
      tester,
      FakeWorker(day: fakeDay(done: {'tablets', 'breakfast', 'walk'})),
    );

    expect(find.text('All done for today'), findsOneWidget);
    expect(find.byKey(const Key('done')).hitTestable(), findsNothing);
  });

  testWidgets('offline with a list already fetched, it carries on', (
    tester,
  ) async {
    final worker = FakeWorker();
    final controller = await open(tester, worker);
    worker.down = true;
    await controller.refresh();
    await tester.pumpAndSettle();

    expect(find.text('Morning tablets'), findsOneWidget);
    await tester.tap(find.byKey(const Key('done')));
    await tester.pumpAndSettle();
    expect(find.text('Breakfast'), findsOneWidget);
  });

  testWidgets('the setup panel points the phone at the family\'s list', (
    tester,
  ) async {
    final worker = FakeWorker(day: fakeDay(done: {'tablets'}));
    final controller = await fakeController(worker: worker);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(Day23App(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('test-panel')));
    await tester.pumpAndSettle();
    expect(find.text(worker.listId), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('list-code-field')),
      'nobody-made-this-list',
    );
    await tester.tap(find.byKey(const Key('use-list')));
    await tester.pumpAndSettle();
    expect(find.textContaining("Couldn't find that list"), findsOneWidget);
    expect(controller.listId, worker.listId);
  });

  testWidgets('a sticker that is not sure asks, with Yes where Done sits', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final worker = FakeWorker();
    final stickers = FakeStickers();
    final controller = await fakeController(worker: worker, stickers: stickers);
    await tester.pumpWidget(Day23App(controller: controller));
    await tester.pumpAndSettle();
    final done = tester.getRect(find.byKey(const Key('done')));

    stickers.tap('walk');
    await tester.pumpAndSettle();
    expect(find.text('Short walk'), findsOneWidget);
    expect(find.text('Did you do this?'), findsOneWidget);
    expect(tester.getRect(find.byKey(const Key('yes'))), done);

    await tester.tap(find.byKey(const Key('not-yet')));
    await tester.pumpAndSettle();
    expect(find.text('Morning tablets'), findsOneWidget);
    expect(worker.taps, isEmpty);

    stickers.tap('walk');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('yes')));
    await tester.pumpAndSettle();
    expect(find.text('Morning tablets'), findsOneWidget);
    expect(find.text('✓ Short walk'), findsOneWidget);
    expect(worker.taps.single['by'], 'tap');

    await tester.pump(noticeFor);
    expect(find.text('✓ Short walk'), findsNothing);
  });

  testWidgets('the setup panel makes stickers, and says plainly without NFC', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final stickers = FakeStickers();
    final controller = await fakeController(stickers: stickers);
    await tester.pumpWidget(Day23App(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('test-panel')));
    await tester.pumpAndSettle();
    for (final key in ['sticker-water', 'write-sticker']) {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
    await tester.pumpAndSettle();
    expect(stickers.writes, ['water']);
    expect(find.textContaining('now ticks 💧 water'), findsOneWidget);

    for (final (status, key) in [
      (NfcStatus.off, 'nfc-off'),
      (NfcStatus.missing, 'nfc-missing'),
    ]) {
      stickers.nfc = status;
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('test-panel')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key(key)), findsOneWidget);
      expect(find.byKey(const Key('write-sticker')), findsNothing);
    }
  });

  testWidgets('the family view shows ticks, guesses the picture and adds', (
    tester,
  ) async {
    final worker = FakeWorker(day: fakeDay(done: {'tablets'}));
    await open(tester, worker);

    await tester.tap(find.byKey(const Key('test-panel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-family')));
    await tester.pumpAndSettle();

    expect(find.text('08:00 Morning tablets'), findsOneWidget);
    expect(find.text('✓ 08:05, by them'), findsOneWidget);
    expect(find.text('Not done yet'), findsNWidgets(2));

    await tester.enterText(
      find.byKey(const Key('add-title')),
      'Evening shower',
    );
    await tester.pump();
    final wash = find.byKey(const Key('card-wash'));
    expect(tester.widget<ChoiceChip>(wash).selected, true);

    await tester.scrollUntilVisible(
      find.byKey(const Key('add')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('add')));
    await tester.pumpAndSettle();

    expect(find.text('Added to every day.'), findsOneWidget);
    expect(
      worker.day.items.map((i) => (i.title, i.time, i.card)),
      contains(('Evening shower', '12:00', 'wash')),
    );
  });

  testWidgets(
    'over the lock it only offers Done, and locking shuts the panel',
    (tester) async {
      final worker = FakeWorker();
      final controller = await fakeController(worker: worker);
      final locked = ValueNotifier(false);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(Day23App(controller: controller, locked: locked));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('test-panel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open-family')));
      await tester.pumpAndSettle();

      locked.value = true;
      await tester.pumpAndSettle();

      expect(find.text('Morning tablets'), findsOneWidget);
      expect(find.byKey(const Key('test-panel')), findsNothing);
      expect(find.byKey(const Key('open-family')), findsNothing);
      expect(find.byKey(const Key('add-title')), findsNothing);

      await tester.tap(find.byKey(const Key('done')));
      await tester.pumpAndSettle();
      expect(find.text('Breakfast'), findsOneWidget);
      expect(worker.day.items.first.done, true);

      locked.value = false;
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('test-panel')), findsOneWidget);
    },
  );

  testWidgets('the setup panel switches always on the lock screen', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('day23/lock'),
      (call) async {
        calls.add(call);
        return call.method == 'alwaysOn' ? false : null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('day23/lock'),
        null,
      ),
    );
    await open(tester, FakeWorker());

    await tester.tap(find.byKey(const Key('test-panel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('always-on-lock')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('always-on-lock')))
          .value,
      true,
    );
    expect([
      for (final call in calls) (call.method, call.arguments),
    ], contains(('setAlwaysOn', true)));
  });

  testWidgets('locking drops a sticker question, and over the lock Yes works', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final worker = FakeWorker();
    final stickers = FakeStickers();
    final controller = await fakeController(worker: worker, stickers: stickers);
    final locked = ValueNotifier(false);
    await tester.pumpWidget(Day23App(controller: controller, locked: locked));
    await tester.pumpAndSettle();
    final done = tester.getRect(find.byKey(const Key('done')));

    stickers.tap('walk');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('yes')), findsOneWidget);
    locked.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Morning tablets'), findsOneWidget);
    expect(find.byKey(const Key('yes')), findsNothing);

    stickers.tap('walk');
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('yes'))), done);
    expect(find.byKey(const Key('test-panel')), findsNothing);
    await tester.tap(find.byKey(const Key('yes')));
    await tester.pumpAndSettle();
    expect(find.text('Morning tablets'), findsOneWidget);
    expect(find.byKey(const Key('test-panel')), findsNothing);
    expect(worker.taps.single, {'card': 'walk', 'by': 'tap', 'id': 'walk'});
    await tester.pump(noticeFor);
  });
}
