/// One thing on the day's list, as the Worker sends it.
class Item {
  const Item({
    required this.id,
    required this.title,
    required this.card,
    required this.kind,
    required this.icon,
    required this.time,
    this.note,
    this.done = false,
    this.doneAt,
    this.doneBy,
  });

  factory Item.fromJson(Map<String, Object?> json) => Item(
    id: json['id']! as String,
    title: json['title']! as String,
    card: json['card']! as String,
    kind: json['kind'] as String? ?? 'task',
    icon: json['icon'] as String? ?? '⭐',
    time: json['time']! as String,
    note: json['note'] as String?,
    done: json['done'] as bool? ?? false,
    doneAt: DateTime.tryParse(json['doneAt'] as String? ?? ''),
    doneBy: json['doneBy'] as String?,
  );

  final String id;
  final String title;

  /// What a tap ticks: `medicine`, `water`, `food` and so on.
  final String card;

  /// `medicine`, `meal`, `appointment` or `task`.
  final String kind;

  /// An emoji.
  final String icon;

  /// "HH:MM" on a UK clock.
  final String time;
  final String? note;
  final bool done;
  final DateTime? doneAt;
  final String? doneBy;

  int get hour => int.parse(time.substring(0, 2));
  int get minute => int.parse(time.substring(3, 5));

  Item ticked(DateTime at, {required String by}) =>
      _with(done: true, doneAt: at, doneBy: by);

  Item cleared() => _with(done: false);

  Item _with({required bool done, DateTime? doneAt, String? doneBy}) => Item(
    id: id,
    title: title,
    card: card,
    kind: kind,
    icon: icon,
    time: time,
    note: note,
    done: done,
    doneAt: doneAt,
    doneBy: doneBy,
  );

  /// What the Worker needs to keep this item as it is.
  Map<String, Object?> toDraft() => {
    'id': id,
    'title': title,
    'time': time,
    'card': card,
    'kind': kind,
    'note': note,
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'card': card,
    'kind': kind,
    'icon': icon,
    'time': time,
    'note': note,
    'done': done,
    'doneAt': doneAt?.toUtc().toIso8601String(),
    'doneBy': doneBy,
  };
}

/// A UK day's items in time order.
class Today {
  const Today({required this.date, required this.items});

  factory Today.fromJson(Map<String, Object?> json) => Today(
    date: json['date']! as String,
    items: [
      for (final item in json['items']! as List)
        Item.fromJson(item as Map<String, Object?>),
    ],
  );

  /// "2026-12-02".
  final String date;
  final List<Item> items;

  /// The one thing to show: the first not done, however late it is.
  Item? get next {
    for (final item in items) {
      if (!item.done) return item;
    }
    return null;
  }

  /// The same items on [date]. A new day starts with nothing ticked.
  Today onDate(String date) => date == this.date
      ? this
      : Today(date: date, items: [for (final item in items) item.cleared()]);

  Today ticking(String id, DateTime at, {String by = 'button'}) => Today(
    date: date,
    items: [
      for (final item in items) item.id == id ? item.ticked(at, by: by) : item,
    ],
  );

  Map<String, Object?> toJson() => {
    'date': date,
    'items': [for (final item in items) item.toJson()],
  };
}
