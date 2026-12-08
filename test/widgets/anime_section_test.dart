import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yuikal/data/anime_exception.dart';
import 'package:yuikal/models/anime.dart';
import 'package:yuikal/widgets/anime_section.dart';

import '../fakes.dart';

Widget _host(Future<List<Anime>> Function() load) => MaterialApp(
      home: Scaffold(
        body: AnimeSection(
          load: load,
          height: 200,
          builder: (items) => Column(
            children: [for (final item in items) Text(item.title)],
          ),
        ),
      ),
    );

void main() {
  testWidgets('an unexpected exception ends loading and shows a friendly error',
      (tester) async {
    await tester.pumpWidget(_host(() async => throw StateError('secret detail')));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Something went wrong while loading.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    // Technical details must never reach the user.
    expect(find.textContaining('secret detail'), findsNothing);
    expect(find.textContaining('Bad state'), findsNothing);
  });

  testWidgets('an exception thrown before the first await is also handled',
      (tester) async {
    await tester.pumpWidget(_host(() => throw StateError('sync failure')));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Something went wrong while loading.'), findsOneWidget);
  });

  testWidgets('an AnimeException still shows its own readable message',
      (tester) async {
    await tester.pumpWidget(_host(() async => throw const AnimeException(
          AnimeErrorKind.network,
          'Could not connect. Check your internet.',
        )));
    await tester.pump();

    expect(find.text('Could not connect. Check your internet.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('Retry runs the load again and shows the content', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_host(() async {
      calls++;
      if (calls == 1) throw StateError('boom');
      return [anime(1, 'Recovered Show')];
    }));
    await tester.pump();
    expect(calls, 1);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(calls, 2);
    expect(find.text('Recovered Show'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a failing Retry shows the error again instead of a spinner',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(_host(() async {
      calls++;
      throw StateError('still down');
    }));
    await tester.pump();
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(calls, 2);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Something went wrong while loading.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('shows a spinner while loading and makes one request',
      (tester) async {
    final gate = Completer<List<Anime>>();
    var calls = 0;
    await tester.pumpWidget(_host(() {
      calls++;
      return gate.future;
    }));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(calls, 1);

    gate.complete([anime(2, 'Loaded Show')]);
    await tester.pump();
    expect(find.text('Loaded Show'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(calls, 1);
  });

  testWidgets('a result that arrives after the widget is gone is ignored',
      (tester) async {
    final gate = Completer<List<Anime>>();
    await tester.pumpWidget(_host(() => gate.future));
    await tester.pump();

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    gate.completeError(StateError('late failure'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
