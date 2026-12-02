import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../list/day_list.dart';
import '../list/uk_time.dart';
import '../services.dart';
import 'debug_panel.dart';
import 'theme.dart';

/// The one screen, as a kitchen radio: the casing holds the clock and the
/// day, and the cream card holds the one thing to do and Done. The next
/// thing peeks out from behind it, quietly, like the next card in a deck.
/// The layout is the same every day, and nothing that matters sits at an
/// edge. A sticker tap that isn't sure asks about one thing, with Yes where
/// Done always is. Over the lock screen it is the same minus the cog, since anything
/// reachable from there is reachable without the PIN.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller, this.locked = false});

  final ListController controller;
  final bool locked;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _tick;
  Timer? _momentTimer;

  /// What was just ticked, while "done today" and Undo show after Done.
  String? _justDone;

  @override
  void initState() {
    super.initState();
    // The clock and the time left step once a minute, never every second.
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _momentTimer?.cancel();
    super.dispose();
  }

  Future<void> _done() async {
    final id = widget.controller.next?.id;
    // The tick counts on the phone straight away, so the moment shows
    // straight away too, without waiting for the Worker.
    final ticking = widget.controller.done();
    if (id != null) {
      setState(() => _justDone = id);
      _momentTimer?.cancel();
      _momentTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _justDone = null);
      });
    }
    await ticking;
  }

  Future<void> _undo() async {
    final id = _justDone;
    _momentTimer?.cancel();
    setState(() => _justDone = null);
    if (id != null) await widget.controller.setDone(id, done: false);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final now = inUk(controller.now);
    final face = Face.at(now.hour);
    final asking = controller.asking;
    final today = controller.today;
    final item = asking ?? today?.next;
    // While a sticker asks, nothing peeks out behind: one question only.
    final then = item == null || asking != null
        ? null
        : today!.items.where((i) => !i.done && i != item).firstOrNull;
    final (icon, title, note) = switch ((today, item)) {
      (_, final item?) when asking != null => (
        cardIcon(item.card),
        item.title,
        'Did you do this?',
      ),
      (null, _) when controller.missing => (
        Icons.search_rounded,
        "This list isn't here",
        'Ask your family to set it up again.',
      ),
      (null, _) when controller.offline => (
        Icons.cloud_outlined,
        'Getting your list',
        "Can't reach it just now. Trying again.",
      ),
      (null, _) => (Icons.cloud_outlined, 'Getting your list', ''),
      (_, final item?) => (cardIcon(item.card), item.title, item.note ?? ''),
      (final today?, null) when today.items.isEmpty => (
        Icons.wb_sunny_outlined,
        'Nothing on the list yet',
        '',
      ),
      _ => (
        Icons.bedtime_outlined,
        'All done for today',
        'Nice one. Have a rest.',
      ),
    };
    final doneToday = today?.items.where((i) => i.done).length ?? 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light status bar text on the casing.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: face.casing,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Column(
              children: [
                _Casing(
                  controller: controller,
                  now: now,
                  face: face,
                  locked: widget.locked,
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: _Deck(
                    face: face,
                    then: then,
                    card: _Card(
                      key: Key(item == null ? 'resting' : 'next'),
                      face: face,
                      icon: icon,
                      card: item?.card,
                      title: title,
                      note: note,
                      time: item?.time,
                      minutesLeft: item == null
                          ? null
                          : _minutesUntil(item.time, now),
                      showDone: item != null,
                      button: asking != null
                          ? ('Yes', const Key('yes'), controller.yes)
                          : ('Done', const Key('done'), _done),
                    ),
                  ),
                ),
                SizedBox(
                  height: 56,
                  child: Center(
                    child: asking != null
                        ? TextButton(
                            key: const Key('not-yet'),
                            onPressed: controller.notYet,
                            style: TextButton.styleFrom(
                              foregroundColor: face.casingText,
                              minimumSize: const Size(200, 56),
                              textStyle: const TextStyle(
                                fontSize: 22,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                            child: const Text('Not yet'),
                          )
                        : _justDone != null && !widget.locked
                        ? _Fit(
                            _Moment(
                              face: face,
                              count: doneToday,
                              onUndo: _undo,
                            ),
                          )
                        : controller.notice != null
                        ? _Fit(
                            Text(
                              controller.notice!,
                              key: const Key('notice'),
                              style: TextStyle(
                                fontSize: 22,
                                color: face.casingText,
                              ),
                            ),
                          )
                        : TestClockBanner(
                            controller: controller,
                            color: face.casingText2,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shrinks a line to fit the width rather than wrapping or cutting it off.
class _Fit extends StatelessWidget {
  const _Fit(this.child, {this.alignment = Alignment.center, this.padding = 0});

  final Widget child;
  final AlignmentGeometry alignment;

  /// Room kept free on each side.
  final double padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: padding),
    child: FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child),
  );
}

int _minutesUntil(String hhmm, DateTime ukNow) {
  final parts = hhmm.split(':');
  final at = int.parse(parts[0]) * 60 + int.parse(parts[1]);
  return at - (ukNow.hour * 60 + ukNow.minute);
}

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Matches the night face: night starts at 8pm.
String _partOfDay(int hour) => hour < 6
    ? 'night'
    : hour < 12
    ? 'morning'
    : hour < 17
    ? 'afternoon'
    : hour < 20
    ? 'evening'
    : 'night';

/// The casing: a big light clock, then the day in words with a sun or a
/// moon, and the date. Only the day and the clock ever sit on the casing.
class _Casing extends StatelessWidget {
  const _Casing({
    required this.controller,
    required this.now,
    required this.face,
    required this.locked,
  });

  final ListController controller;
  final DateTime now;
  final Face face;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final clockSize = MediaQuery.sizeOf(context).height < 760 ? 80.0 : 104.0;
    final night = face == Face.night;
    final words = TextStyle(fontSize: 26, height: 1.15, color: face.casingText);
    return Stack(
      children: [
        Column(
          children: [
            const SizedBox(height: 8),
            Semantics(
              label: 'The time is ${ukClock(now)}',
              excludeSemantics: true,
              // Kept clear of the cog in the corner.
              child: _Fit(
                Text(
                  '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
                  key: const Key('clock'),
                  style: TextStyle(
                    fontSize: clockSize,
                    height: 0.95,
                    fontWeight: FontWeight.w300,
                    letterSpacing: -0.035 * clockSize,
                    color: face.casingText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                padding: 48,
              ),
            ),
            const SizedBox(height: 10),
            _Fit(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      night
                          ? Icons.dark_mode_outlined
                          : Icons.wb_sunny_outlined,
                      size: 28,
                      color: night ? face.casingText2 : Brand.brass,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${_days[now.weekday - 1]} ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: _partOfDay(now.hour),
                          style: TextStyle(color: face.casingText2),
                        ),
                      ],
                    ),
                    style: words,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            _Fit(
              Text(
                '${now.day} ${_months[now.month - 1]}',
                key: const Key('date'),
                style: words,
              ),
            ),
          ],
        ),
        if (!locked)
          Positioned(
            top: 0,
            right: 0,
            child: IconTheme(
              data: IconThemeData(color: face.casingText2),
              child: DebugButton(controller: controller),
            ),
          ),
      ],
    );
  }
}

/// The deck: the card on top, and the next thing peeking out from behind
/// it, narrower and quieter. Only ever one card behind, never a pile of
/// what's left.
class _Deck extends StatelessWidget {
  const _Deck({required this.face, required this.then, required this.card});

  static const peek = 60.0;
  static const tuck = 28.0;

  final Face face;
  final Item? then;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    final next = then;
    return Stack(
      children: [
        if (next != null)
          Positioned(
            left: 14,
            right: 14,
            bottom: 0,
            height: peek + tuck,
            child: Container(
              key: const Key('then'),
              padding: const EdgeInsets.fromLTRB(20, tuck, 20, 0),
              decoration: BoxDecoration(
                color: face.pill,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
              ),
              child: Semantics(
                label: 'Then: ${next.title}',
                excludeSemantics: true,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    cardGlyph(next.card, size: 28, color: face.text2),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        next.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 22, color: face.text2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned.fill(bottom: peek, child: card),
      ],
    );
  }
}

/// The cream card: the icon in its halo beside the one thing, when it is,
/// its note, and Done pinned to the bottom so it never moves.
class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.face,
    required this.icon,
    required this.card,
    required this.title,
    required this.note,
    required this.time,
    required this.minutesLeft,
    required this.showDone,
    required this.button,
  });

  final Face face;
  final IconData icon;
  final String? card;
  final String title;
  final String note;
  final String? time;
  final int? minutesLeft;
  final bool showDone;

  /// Done, or Yes while a sticker asks: always in the same place.
  final (String, Key, VoidCallback) button;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: face.card,
        borderRadius: BorderRadius.circular(32),
      ),
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
      child: Column(
        children: [
          Expanded(
            // Long words shrink to fit rather than being cut off.
            child: LayoutBuilder(
              builder: (context, box) => Align(
                alignment: Alignment.topLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: box.maxWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            ExcludeSemantics(
                              child: Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: face.halo,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: card == 'medicine'
                                      ? Capsule(size: 42, color: face.icon)
                                      : Icon(icon, size: 40, color: face.icon),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                title,
                                key: const Key('title'),
                                maxLines: 3,
                                style: TextStyle(
                                  fontSize: 40,
                                  height: 1.05,
                                  letterSpacing: -0.02 * 40,
                                  fontWeight: FontWeight.w700,
                                  color: face.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (time != null) ...[
                          const SizedBox(height: 14),
                          _Fit(
                            _When(
                              face: face,
                              time: time!,
                              minutesLeft: minutesLeft!,
                            ),
                            alignment: Alignment.centerLeft,
                          ),
                        ],
                        if (note.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            note,
                            maxLines: 3,
                            style: TextStyle(
                              fontSize: 24,
                              height: 1.3,
                              color: face.text,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Visibility(
            visible: showDone,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: SizedBox(
              width: double.infinity,
              height: 120,
              child: FilledButton.icon(
                key: button.$2,
                onPressed: button.$3,
                icon: const Icon(Icons.check_rounded, size: 44),
                label: Text(button.$1),
                style: FilledButton.styleFrom(
                  backgroundColor: face.done,
                  foregroundColor: face.doneText,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// When it is, quietly: a teal slice of the hour beside the words. Over an
/// hour away there's no slice, just the time. Nothing is ever late: once
/// its time has come, it just says now.
class _When extends StatelessWidget {
  const _When({
    required this.face,
    required this.time,
    required this.minutesLeft,
  });

  final Face face;
  final String time;
  final int minutesLeft;

  @override
  Widget build(BuildContext context) {
    final words = minutesLeft <= 0
        ? 'Now'
        : minutesLeft < 60
        ? 'In $minutesLeft minute${minutesLeft == 1 ? '' : 's'}'
        : null;
    final style = TextStyle(
      fontSize: 24,
      color: face.text2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (words != null) ...[
          SizedBox(
            width: 28,
            height: 28,
            child: CustomPaint(
              painter: _Slice(
                fraction: minutesLeft <= 0 ? 1 : minutesLeft / 60,
                ring: minutesLeft <= 0,
                color: face.done,
                track: face.text2.withValues(alpha: 0.25),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Text(time, style: style),
        if (words != null) ...[
          Text('  ·  ', style: style),
          Text(words, style: style),
        ],
      ],
    );
  }
}

/// Straight after Done: how many are done today, and a way to take it
/// back. It shows for a few seconds and goes, so it never sits there as a
/// score.
class _Moment extends StatelessWidget {
  const _Moment({
    required this.face,
    required this.count,
    required this.onUndo,
  });

  final Face face;
  final int count;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('moment'),
      padding: const EdgeInsets.only(left: 18),
      decoration: BoxDecoration(
        color: face.pill,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_rounded, size: 24, color: face.icon),
          const SizedBox(width: 8),
          Text(
            '$count done today',
            style: TextStyle(fontSize: 20, color: face.text),
          ),
          const SizedBox(width: 4),
          TextButton(
            key: const Key('undo'),
            onPressed: onUndo,
            style: TextButton.styleFrom(
              foregroundColor: face.text2,
              minimumSize: const Size(64, 48),
              textStyle: const TextStyle(
                fontSize: 20,
                decoration: TextDecoration.underline,
              ),
            ),
            child: const Text('Undo'),
          ),
        ],
      ),
    );
  }
}

class _Slice extends CustomPainter {
  _Slice({
    required this.fraction,
    required this.ring,
    required this.color,
    required this.track,
  });

  final double fraction;
  final bool ring;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final centre = rect.center;
    final radius = size.shortestSide / 2;
    canvas.drawCircle(
      centre,
      radius - 1,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    if (ring) {
      canvas.drawCircle(
        centre,
        radius - 2,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      return;
    }
    // The slice ends at twelve o'clock and shrinks towards it.
    final sweep = 2 * math.pi * fraction.clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: radius - 3),
      -math.pi / 2 - sweep,
      sweep,
      true,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Slice old) =>
      old.fraction != fraction || old.ring != ring || old.color != color;
}
