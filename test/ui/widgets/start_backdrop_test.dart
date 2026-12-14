import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/ui/widgets/start_backdrop.dart';

void main() {
  // A tester saw two vehicles drive over each other on the phone's start
  // page: no two patrols may come so close that their vehicles overlap
  // (the hull fills about two thirds of its square).
  for (final size in const [
    Size(390, 844),
    Size(430, 932),
    Size(1366, 1024),
    Size(1440, 900),
  ]) {
    test('the patrols keep apart on $size', () {
      final tank = backdropTank(size);
      for (var step = 0; step < 2000; step++) {
        final places = backdropPlaces(size, step / 2000);
        for (var i = 0; i < places.length; i++) {
          for (var j = i + 1; j < places.length; j++) {
            expect(
              (places[i] - places[j]).distance,
              greaterThan(tank * 0.9),
              reason: 'patrols $i and $j at ${step / 2000}',
            );
          }
        }
      }
    });
  }
}
