import 'package:flutter_test/flutter_test.dart';

Future<void> untilVisible(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(finder, findsWidgets);
}

/// Isolate/raster work needs real event-loop time; route animations use test time.
Future<void> advanceMap(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

/// Opens the actions under the map's search (Directions, Gallery, Tools),
/// which stay hidden until asked for.
Future<void> showMapActions(WidgetTester tester) async {
  await untilVisible(tester, find.byTooltip('Show map actions'));
  await tester.tap(find.byTooltip('Show map actions'));
  await advanceMap(tester);
}
