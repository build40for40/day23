import '../list/day_list.dart';
import '../list/uk_time.dart';

/// A sticker tap ticks straight away only for a thing due from this long
/// before its time...
const windowBefore = Duration(minutes: 60);

/// ...to this long after it.
const windowAfter = Duration(hours: 2);

/// A second tap of the same sticker this soon after one that ticked is a
/// double read, not the next dose.
const repeatWithin = Duration(minutes: 2);

/// What a tap of a sticker for one card means right now.
sealed class TapDecision {
  const TapDecision();
}

/// It's clearly this one: tick it.
final class TickNow extends TapDecision {
  const TickNow(this.item);
  final Item item;
}

/// Probably this one, but check first.
final class AskAbout extends TapDecision {
  const AskAbout(this.item);
  final Item item;
}

/// Nothing left today with that card.
final class NothingToDo extends TapDecision {
  const NothingToDo();
}

/// The same sticker read twice: do nothing at all.
final class Repeat extends TapDecision {
  const Repeat();
}

/// The last tap that ticked something.
typedef LastTick = ({String card, DateTime at});

/// Decides what a tap of the sticker for [card] does to today's [items] at
/// [now]. Things don't have to be done in order, but nothing is ticked
/// without asking unless exactly one thing with that card is due.
TapDecision decideTap(
  List<Item> items,
  String card,
  DateTime now, {
  LastTick? lastTick,
}) {
  if (lastTick != null &&
      lastTick.card == card &&
      now.difference(lastTick.at).abs() < repeatWithin) {
    return const Repeat();
  }
  final candidates = [
    for (final item in items)
      if (!item.done && item.card == card) item,
  ];
  if (candidates.isEmpty) return const NothingToDo();

  Duration away(Item item) =>
      ukTimeOn(now, item.hour, item.minute).difference(now);
  final due = candidates.where((item) {
    final until = away(item);
    return until <= windowBefore && -until <= windowAfter;
  }).toList();
  if (due.length == 1) return TickNow(due.single);

  var nearest = candidates.first;
  for (final item in candidates.skip(1)) {
    if (away(item).abs() < away(nearest).abs()) nearest = item;
  }
  return AskAbout(nearest);
}
