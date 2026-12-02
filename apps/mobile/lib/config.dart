/// Where the app finds the api Worker. Production by default; point it at
/// `pnpm dev` with `--dart-define=API_BASE=http://<host>:8787/day23/api/v1`.
final apiBase = Uri.parse(
  const String.fromEnvironment(
    'API_BASE',
    defaultValue: 'https://build40for40.com/day23/api/v1',
  ),
);

/// The family's page for [listId], served by the same Worker.
Uri familyPage(String listId) =>
    apiBase.replace(path: '/day23/family', queryParameters: {'list': listId});
