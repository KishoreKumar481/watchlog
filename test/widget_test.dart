import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watchlog/core/theme.dart';

void main() {
  testWidgets('App theme is dark', (WidgetTester tester) async {
    expect(AppTheme.darkTheme.brightness, Brightness.dark);
    expect(AppTheme.accentRed.toARGB32(), 0xFFE50914);
  });
}
