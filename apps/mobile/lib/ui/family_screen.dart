import 'package:flutter/material.dart';

import '../list/cards.dart';
import '../list/day_list.dart';
import '../list/uk_time.dart';
import '../services.dart';
import 'theme.dart';

/// For family and carers: what's been ticked today and when, and the day
/// itself to add to, tick, undo and remove from. The only place with
/// typing.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key, required this.controller});

  final ListController controller;

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  var _time = const TimeOfDay(hour: 12, minute: 0);
  var _card = 'other';
  var _cardPicked = false;
  var _message = '';

  ListController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _title.addListener(() {
      if (_cardPicked) return;
      final guess = guessCard(_title.text);
      if (guess != _card) setState(() => _card = guess);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  String get _timeText => '${_two(_time.hour)}:${_two(_time.minute)}';

  Future<void> _run(Future<String?> change, {String ok = ''}) async {
    final failed = await change;
    if (!mounted) return;
    setState(() {
      _message = switch (failed) {
        null => ok,
        'medicine_needs_tap' => 'Only they can tick their medicine.',
        'network' => "Can't reach the list just now. Try again in a moment.",
        _ => "That didn't work. Try again in a moment.",
      };
    });
  }

  Future<void> _add() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _message = 'Give it a few words first.');
      return;
    }
    final note = _note.text.trim();
    await _run(
      _c.addItem(
        title: title,
        time: _timeText,
        card: _card,
        note: note.isEmpty ? null : note,
      ),
      ok: 'Added to every day.',
    );
    if (!mounted || _message != 'Added to every day.') return;
    _title.clear();
    _note.clear();
    setState(() {
      _card = 'other';
      _cardPicked = false;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  static const _who = {
    'tap': 'by them, with a card',
    'button': 'by them',
    'family': 'by family',
  };

  String _status(Item item) {
    final at = item.doneAt;
    if (!item.done || at == null) return 'Not done yet';
    return '✓ ${ukClock(at)}, ${_who[item.doneBy] ?? 'by ${item.doneBy}'}';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Family view')),
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final today = _c.today;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
            children: [
              const Label('Today (UK time)'),
              if (today == null || today.items.isEmpty)
                const Text('Nothing on the list yet.'),
              for (final item in today?.items ?? const <Item>[])
                _ItemRow(
                  key: Key('item-${item.id}'),
                  item: item,
                  status: _status(item),
                  onTick: item.done || item.card == 'medicine'
                      ? null
                      : () => _run(_c.setDone(item.id, done: true)),
                  onUndo: item.done
                      ? () => _run(_c.setDone(item.id, done: false))
                      : null,
                  onRemove: () => _run(
                    _c.removeItem(item.id),
                    ok: 'Removed from every day.',
                  ),
                ),
              if (_message.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _message,
                    key: const Key('family-message'),
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const Label('Add to every day'),
              TextField(
                key: const Key('add-title'),
                controller: _title,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'What',
                  hintText: 'Drink a glass of water',
                  border: OutlineInputBorder(),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('add-time'),
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule),
                  label: Text('When: $_timeText'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('add-note'),
                controller: _note,
                maxLength: 160,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'A note for them (optional)',
                  hintText: 'The blue box by the kettle',
                  border: OutlineInputBorder(),
                ),
              ),
              Text('Which picture goes with it?', style: text.bodyMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final card in cards)
                    ChoiceChip(
                      key: Key('card-${card.id}'),
                      avatar: cardGlyph(
                        card.id,
                        size: 20,
                        color: Brand.deepTeal,
                      ),
                      label: Text(card.label),
                      showCheckmark: false,
                      selectedColor: Brand.tealMist,
                      backgroundColor: Brand.cream,
                      side: BorderSide(
                        color: _card == card.id ? Brand.teal : Brand.line,
                        width: 2,
                      ),
                      selected: _card == card.id,
                      onSelected: (_) => setState(() {
                        _card = card.id;
                        _cardPicked = true;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 56,
                child: FilledButton(
                  key: const Key('add'),
                  onPressed: _add,
                  child: const Text('Add'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.item,
    required this.status,
    required this.onTick,
    required this.onUndo,
    required this.onRemove,
  });

  final Item item;
  final String status;
  final VoidCallback? onTick;
  final VoidCallback? onUndo;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final note = item.note;
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Brand.line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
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
              child: cardGlyph(item.card, size: 24, color: Brand.deepTeal),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.time} ${item.title}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Calm.ink,
                  ),
                ),
                if (note != null)
                  Text(
                    note,
                    style: const TextStyle(fontSize: 14, color: Calm.soft),
                  ),
                Text(
                  status,
                  style: TextStyle(
                    fontSize: 14,
                    color: item.done ? Calm.go : Calm.soft,
                    fontWeight: item.done ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          if (onUndo != null)
            TextButton(onPressed: onUndo, child: const Text('Undo'))
          else if (onTick != null)
            IconButton(
              tooltip: 'Mark done',
              onPressed: onTick,
              icon: const Icon(Icons.check),
            ),
          IconButton(
            tooltip: 'Remove',
            onPressed: onRemove,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}
