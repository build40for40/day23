import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'config.dart';
import 'escalation/alerts.dart';
import 'escalation/escalation.dart';
import 'list/list_store.dart';
import 'list/uk_time.dart';
import 'nfc/stickers.dart';
import 'services.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  initUkTime();
  final store = ListStore(AppJsonFile());
  await store.load();
  final escalation = LocalEscalation();
  await escalation.init();
  final services = Services(
    store: store,
    api: ApiClient(base: apiBase),
    escalation: escalation,
    stickers: Platform.isAndroid ? AndroidStickers() : const NoStickers(),
  );
  runApp(Day23App(controller: ListController(services)));
}

/// How often the app asks the Worker for the list while it's open.
const refreshEvery = Duration(seconds: 30);

class Day23App extends StatefulWidget {
  const Day23App({super.key, required this.controller});

  final ListController controller;

  @override
  State<Day23App> createState() => _Day23AppState();
}

class _Day23AppState extends State<Day23App> with WidgetsBindingObserver {
  StreamSubscription<AlertPayload>? _taps;
  StreamSubscription<String>? _stickers;
  Timer? _timer;

  ListController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _taps = _c.services.escalation.taps.listen((_) => _c.refresh());
    _stickers = _c.services.stickers.taps.listen(_c.sticker);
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
    _timer?.cancel();
    unawaited(_taps?.cancel());
    unawaited(_stickers?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Day23',
      debugShowCheckedModeBanner: false,
      theme: calmTheme(),
      home: ListenableBuilder(
        listenable: _c,
        builder: (context, _) => HomeScreen(controller: _c),
      ),
    );
  }
}
