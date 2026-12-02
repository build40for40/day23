import 'package:flutter/material.dart';

import '../services.dart';
import 'debug_panel.dart';
import 'theme.dart';

/// The one screen: the next thing only, with one big Done in the middle.
/// The layout is the same every day, and nothing that matters sits at an
/// edge. A sticker tap that isn't sure asks about one thing, with Yes where
/// Done always is. Over the lock screen it is the same minus the cog, since
/// anything reachable from there is reachable without the PIN.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller, this.locked = false});

  final ListController controller;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final asking = controller.asking;
    if (asking != null) {
      return _OneThing(
        controller: controller,
        locked: locked,
        viewKey: 'asking',
        time: asking.time,
        icon: asking.icon,
        title: asking.title,
        note: 'Did you do this?',
        button: ('Yes', const Key('yes'), controller.yes),
        under: TextButton(
          key: const Key('not-yet'),
          onPressed: controller.notYet,
          style: TextButton.styleFrom(
            foregroundColor: Calm.soft,
            minimumSize: const Size(200, 56),
            textStyle: const TextStyle(fontSize: 22),
          ),
          child: const Text('Not yet'),
        ),
      );
    }
    final today = controller.today;
    final item = today?.next;
    final (icon, title, note) = switch ((today, item)) {
      (null, _) when controller.missing => (
        '🔎',
        "This list isn't here",
        'Ask your family to set it up again.',
      ),
      (null, _) when controller.offline => (
        '☁️',
        'Getting your list',
        "Can't reach it just now. Trying again.",
      ),
      (null, _) => ('☁️', 'Getting your list', ''),
      (_, final item?) => (item.icon, item.title, item.note ?? ''),
      (final today?, null) when today.items.isEmpty => (
        '☀️',
        'Nothing on the list yet',
        '',
      ),
      _ => ('🌙', 'All done for today', 'Nothing else to do. Well done.'),
    };
    return _OneThing(
      controller: controller,
      locked: locked,
      viewKey: item == null ? 'resting' : 'next',
      time: item?.time ?? '',
      icon: icon,
      title: title,
      note: note,
      button: item == null
          ? null
          : ('Done', const Key('done'), controller.done),
      under: Text(
        controller.notice ?? '',
        key: const Key('notice'),
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleLarge,
      ),
    );
  }
}

/// The three rows every view shares, so nothing moves between them.
class _OneThing extends StatelessWidget {
  const _OneThing({
    required this.controller,
    required this.locked,
    required this.viewKey,
    required this.time,
    required this.icon,
    required this.title,
    required this.note,
    required this.button,
    required this.under,
  });

  final ListController controller;
  final bool locked;
  final String viewKey;
  final String time;
  final String icon;
  final String title;
  final String note;
  final (String, Key, VoidCallback)? button;
  final Widget under;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (label, key, onPressed) =
        button ?? ('Done', const Key('done'), () {});
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(time, style: text.titleLarge),
                    if (!locked)
                      Align(
                        alignment: Alignment.centerRight,
                        child: DebugButton(controller: controller),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      key: Key(viewKey),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: Text(
                            icon,
                            style: const TextStyle(fontSize: 112, height: 1.1),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 126,
                          child: Center(
                            child: Text(
                              title,
                              key: const Key('title'),
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: text.displaySmall,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 84,
                          child: Text(
                            note,
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleLarge,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Visibility(
                          visible: button != null,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: SizedBox(
                            width: 280,
                            height: 128,
                            child: FilledButton(
                              key: key,
                              onPressed: onPressed,
                              style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(32),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 40,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: Text(label),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(height: 56, child: Center(child: under)),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 48,
                child: Center(child: TestClockBanner(controller: controller)),
              ),
            ],
          ),
        ),
      ),
      backgroundColor: Calm.paper,
    );
  }
}
