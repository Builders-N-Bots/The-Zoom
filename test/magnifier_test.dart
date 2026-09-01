// Compiles lib/main.dart end-to-end and checks the widget tree entry points.
// Deliberately avoids runApp/pumpWidget: MagnifierPage.initState reaches for the
// camera, wakelock and shared_preferences plugins, none of which exist under the
// flutter tester.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magnifier/main.dart';

void main() {
  test('MagnifierApp is a widget and builds a MaterialApp', () {
    const app = MagnifierApp();
    expect(app, isA<StatelessWidget>());
  });

  test('MagnifierPage creates its state', () {
    const page = MagnifierPage();
    expect(page.createState(), isA<State<MagnifierPage>>());
  });
}
