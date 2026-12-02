import 'package:day23/list/cards.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('guesses the card from what the family typed', () {
    expect(guessCard('Morning tablets'), 'medicine');
    expect(guessCard('Glass of water'), 'water');
    expect(guessCard('Toast for breakfast'), 'food');
    expect(guessCard('Physio stretches'), 'walk');
    expect(guessCard('Brush teeth'), 'wash');
    expect(guessCard('Get dressed'), 'dress');
    expect(guessCard('Dentist with Dr Okafor'), 'out');
    expect(guessCard('Ring Alex'), 'other');
  });

  test('every card has a picture and a name', () {
    expect({for (final card in cards) card.id}, hasLength(8));
    expect(cards.every((c) => c.emoji.isNotEmpty && c.label.isNotEmpty), true);
  });
}
