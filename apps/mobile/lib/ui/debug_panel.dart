import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../escalation/alerts.dart';
import '../escalation/phone_lock.dart';
import '../list/uk_time.dart';
import '../services.dart';
import 'family_screen.dart';
import 'stickers_screen.dart';
import 'theme.dart';

/// Whether the setup and test panel is built in. On for now, while the
/// family sets the phone up through it and the reminders are being tried
/// out by hand: `--dart-define=TEST_PANEL=false` leaves it out.
const testPanel = bool.fromEnvironment('TEST_PANEL', defaultValue: true);

/// How long before a reminder the "jump to" button lands, so the phone's
/// own alarm is the thing that fires.
const jumpLead = Duration(seconds: 10);

/// Opens the panel. Small and out of the way on purpose.
class DebugButton extends StatelessWidget {
  const DebugButton({super.key, required this.controller});

  final ListController controller;

  @override
  Widget build(BuildContext context) {
    if (!testPanel) return const SizedBox.shrink();
    return IconButton(
      key: const Key('test-panel'),
      tooltip: 'Setup and test panel',
      icon: const Icon(Icons.settings_outlined),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => DebugPanel(controller: controller),
      ),
    );
  }
}

/// Says so while the app's clock isn't the phone's.
class TestClockBanner extends StatelessWidget {
  const TestClockBanner({
    super.key,
    required this.controller,
    required this.color,
  });

  final ListController controller;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final skew = controller.clockSkew;
    if (skew == Duration.zero) return const SizedBox.shrink();
    return Text(
      'Test clock: ${ukClock(controller.now)}, '
      '${spokenDuration(skew)} ahead of the phone.',
      key: const Key('test-clock'),
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: color),
    );
  }
}

/// For the family and the team, never the person: which list this phone
/// follows, making stickers, and the tools for trying the reminders by hand
/// (move the app's clock, see what's booked, fire one now).
class DebugPanel extends StatefulWidget {
  const DebugPanel({super.key, required this.controller});

  final ListController controller;

  @override
  State<DebugPanel> createState() => _DebugPanelState();
}

class _DebugPanelState extends State<DebugPanel> {
  final _code = TextEditingController();
  Timer? _tick;
  int? _pending;
  String _message = '';
  var _alwaysOn = false;

  ListController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    unawaited(_count());
    unawaited(
      PhoneLock.alwaysOn().then((on) {
        if (mounted) setState(() => _alwaysOn = on);
      }),
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _count() async {
    final pending = await _c.services.escalation.pendingCount();
    if (mounted) setState(() => _pending = pending);
  }

  Future<void> _skew(Duration skew) async {
    await _c.setClockSkew(skew);
    await _count();
  }

  Future<void> _jump(DateTime moment) async {
    await _c.jumpTo(moment, lead: jumpLead);
    await _count();
  }

  Future<void> _use() async {
    final id = _code.text.trim();
    if (id.isEmpty) return;
    final ok = await _c.useList(id);
    if (!mounted) return;
    setState(() {
      _message = ok
          ? 'This phone now follows that list.'
          : "Couldn't find that list. Check the code.";
    });
    if (ok) _code.clear();
    await _count();
  }

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _message = message);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = _c.now;
    final today = _c.today;
    final id = _c.listId;
    final alerts = today == null
        ? const <PlannedAlert>[]
        : alertsFor(today, now);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          32 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        children: [
          Text('Setup and test panel', style: text.bodyLarge),
          const SizedBox(height: 12),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('open-family'),
              onPressed: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push(
                  MaterialPageRoute<void>(
                    builder: (_) => FamilyScreen(controller: _c),
                  ),
                );
              },
              child: const Text('Family view: edit the day, see ticks'),
            ),
          ),
          SwitchListTile(
            key: const Key('always-on-lock'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Always show on the lock screen'),
            subtitle: const Text(
              'The next thing and Done, every time the phone is woken. '
              'Android only.',
            ),
            value: _alwaysOn,
            onChanged: (on) async {
              setState(() => _alwaysOn = on);
              await PhoneLock.setAlwaysOn(on);
            },
          ),
          const Label('This phone\'s list'),
          SelectableText(
            id ?? 'No list yet',
            key: const Key('list-code'),
            style: text.bodyMedium,
          ),
          if (id != null)
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  key: const Key('copy-family-link'),
                  label: const Text('Copy the family link'),
                  onPressed: () => _copy(
                    familyPage(id).toString(),
                    'Family link copied. Only share it with family and carers.',
                  ),
                ),
                ActionChip(
                  label: const Text('Fetch the list now'),
                  onPressed: () async {
                    await _c.refresh();
                    await _count();
                  },
                ),
              ],
            ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('list-code-field'),
            controller: _code,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Follow another list: paste its code',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _use(),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              key: const Key('use-list'),
              onPressed: _use,
              child: const Text('Use this list'),
            ),
          ),
          if (_message.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_message, key: const Key('panel-message')),
            ),
          StickersEntry(controller: _c),
          const Label('Clock'),
          Text(
            'App ${ukClock(now)}:${now.second.toString().padLeft(2, '0')} · '
            'phone ${ukClock(DateTime.now())} · '
            '${_c.clockSkew == Duration.zero ? 'in step' : '${spokenDuration(_c.clockSkew)} ahead'}',
            key: const Key('test-clock-readout'),
            style: text.bodyMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (label, step) in const [
                ('+5 min', Duration(minutes: 5)),
                ('+1 hour', Duration(hours: 1)),
                ('+1 day', Duration(days: 1)),
              ])
                ActionChip(
                  label: Text(label),
                  onPressed: () => _skew(_c.clockSkew + step),
                ),
              if (alerts.isNotEmpty)
                ActionChip(
                  key: const Key('jump-next'),
                  label: const Text('10s before next reminder'),
                  onPressed: () => _jump(alerts.first.at),
                ),
              ActionChip(
                key: const Key('clock-reset'),
                label: const Text('Reset'),
                onPressed: () => _skew(Duration.zero),
              ),
            ],
          ),
          Label('Reminders (${_pending ?? '…'} booked on the phone)'),
          if (alerts.isEmpty) const Text('Nothing to come.'),
          for (final alert in alerts.take(10))
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(alert.title),
              subtitle: Text('${ukDate(alert.at)} at ${ukClock(alert.at)}'),
              trailing: TextButton(
                onPressed: () => _c.services.escalation.fireNow(alert),
                child: const Text('Fire now'),
              ),
            ),
        ],
      ),
    );
  }
}
