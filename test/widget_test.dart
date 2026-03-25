import 'package:flutter_test/flutter_test.dart';

import 'package:pamoja_thrift/main.dart';

void main() {
  testWidgets('App renders login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const PamojaThriftApp());
    expect(find.text('Pamoja Thrift'), findsOneWidget);
  });
}
