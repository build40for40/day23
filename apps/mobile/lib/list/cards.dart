/// What a card looks like to the family when they pick one.
class CardInfo {
  const CardInfo(this.id, this.emoji, this.label);

  final String id;
  final String emoji;
  final String label;
}

/// Every card an item can have. The card picks its icon and is what ticks
/// it.
const cards = [
  CardInfo('medicine', '💊', 'Medicine'),
  CardInfo('water', '💧', 'Water'),
  CardInfo('food', '🍽️', 'Food'),
  CardInfo('walk', '🚶', 'Walk'),
  CardInfo('wash', '🚿', 'Wash'),
  CardInfo('dress', '👕', 'Get dressed'),
  CardInfo('out', '🚪', 'Going out'),
  CardInfo('other', '⭐', 'Other'),
];

final _keywords = <String, RegExp>{
  'medicine': _words(
    'pill|pills|tablet|tablets|medicine|meds|medication|inhaler|dose',
  ),
  'water': _words('water|drink|tea|coffee|glass|cuppa'),
  'food': _words(
    'breakfast|lunch|dinner|supper|eat|snack|meal|cook|toast|sandwich',
  ),
  'walk': _words('walk|stroll|exercise|physio|stretch'),
  'wash': _words('shower|bath|wash|teeth|brush'),
  'dress': _words('dress|dressed|clothes|blazer|shoes|outfit'),
  'out': _words(
    'doctor|gp|dentist|appointment|hospital|shop|shops|bus|leave|out',
  ),
};

RegExp _words(String any) => RegExp('\\b($any)\\b', caseSensitive: false);

/// A first guess at the card from what the family typed. They can always
/// change it.
String guessCard(String title) {
  for (final MapEntry(key: card, value: pattern) in _keywords.entries) {
    if (pattern.hasMatch(title)) return card;
  }
  return 'other';
}
