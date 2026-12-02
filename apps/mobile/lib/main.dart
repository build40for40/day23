import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api/api_client.dart';
import 'config.dart';
import 'escalation/alerts.dart';
import 'escalation/escalation.dart';
import 'escalation/phone_lock.dart';
import 'list/list_store.dart';
import 'list/uk_time.dart';
import 'nfc/stickers.dart';
import 'services.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = await _start();
  final lock = PhoneLock();
  await lock.check();
  runApp(Day23App(controller: controller, locked: lock));
}

Future<ListController> _start({bool background = false}) async {
  initUkTime();
  final store = ListStore(AppJsonFile());
  await store.load();
  final escalation = LocalEscalation(onDone: doneFromNotification);
  await escalation.init();
  return ListController(
    Services(
      store: store,
      api: ApiClient(base: apiBase),
      escalation: escalation,
      stickers: Platform.isAndroid && !background
          ? AndroidStickers()
          : const NoStickers(),
    ),
    askPermissions: !background,
  );
}

/// Done on what's next, run in the background while the phone stays
/// locked. It's the person's own phone, so medicine counts too.
@pragma('vm:entry-point')
Future<void> doneFromNotification(NotificationResponse response) async {
  final payload = AlertPayload.parse(response.payload);
  if (response.actionId != doneAction || payload == null) return;
  final controller = await _start(background: true);
  await controller.done(itemId: payload.itemId);
}

/// How often the app asks the Worker for the list while it's open.
const refreshEvery = Duration(seconds: 30);

class Day23App extends StatefulWidget {
  const Day23App({super.key, required this.controller, this.locked});

  final ListController controller;

  /// While true the app is over the lock screen, so it shows the next thing
  /// and Done and nothing that leads anywhere else.
  final ValueListenable<bool>? locked;

  @override
  State<Day23App> createState() => _Day23AppState();
}

class _Day23AppState extends State<Day23App> with WidgetsBindingObserver {
  StreamSubscription<AlertPayload>? _taps;
  StreamSubscription<StickerSeen>? _stickers;
  Timer? _timer;
  final _navigator = GlobalKey<NavigatorState>();

  ListController get _c => widget.controller;

  bool get _locked => widget.locked?.value ?? false;

  // Android reads no stickers while locked, so a question still up is
  // from before the lock and would only be stale on the next wake.
  void _onLock() {
    if (!_locked) return;
    _navigator.currentState?.popUntil((route) => route.isFirst);
    if (_c.asking != null) _c.notYet();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.locked?.addListener(_onLock);
    _taps = _c.services.escalation.taps.listen((_) => _c.refresh());
    _stickers = _c.services.stickers.seen.listen(_c.stickerSeen);
    unawaited(_c.services.stickers.start());
    _timer = Timer.periodic(refreshEvery, (_) => _c.refresh());
    unawaited(_c.refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(_c.services.stickers.start());
    unawaited(_c.refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.locked?.removeListener(_onLock);
    _timer?.cancel();
    unawaited(_taps?.cancel());
    unawaited(_stickers?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      title: 'Day23',
      debugShowCheckedModeBanner: false,
      theme: calmTheme(),
      home: ListenableBuilder(
        listenable: Listenable.merge([_c, widget.locked]),
        builder: (context, _) => HomeScreen(controller: _c, locked: _locked),
      ),
    );
  }
}
