import 'package:day23/list/uk_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(initUkTime);

  test('shows UK time in winter and summer', () {
    expect(ukClock(DateTime.utc(2026, 12, 2, 16, 5)), '16:05');
    expect(ukClock(DateTime.utc(2026, 7, 1, 15, 5)), '16:05');
  });

  test('turns a UK clock time into an instant', () {
    final winter = DateTime.utc(2026, 12, 2, 9);
    expect(ukTimeOn(winter, 16, 0), DateTime.utc(2026, 12, 2, 16));
    final summer = DateTime.utc(2026, 7, 1, 9);
    expect(ukTimeOn(summer, 16, 0), DateTime.utc(2026, 7, 1, 15));
  });

  test('keeps the wall clock time across the clocks changing', () {
    final beforeTheChange = DateTime.utc(2027, 3, 27, 9);
    expect(
      ukTimeOn(beforeTheChange, 8, 0, daysLater: 1),
      DateTime.utc(2027, 3, 28, 7),
    );
  });

  test('turns the date over at UK midnight', () {
    expect(ukDate(DateTime.utc(2026, 7, 1, 22, 59)), '2026-07-01');
    expect(ukDate(DateTime.utc(2026, 7, 1, 23)), '2026-07-02');
  });

  test('says how long', () {
    expect(
      spokenDuration(const Duration(hours: 2, minutes: 5)),
      '2 hours 5 minutes',
    );
    expect(spokenDuration(const Duration(minutes: 1)), '1 minute');
    expect(spokenDuration(const Duration(seconds: 20)), 'under a minute');
  });
}
