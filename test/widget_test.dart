import 'package:flutter_test/flutter_test.dart';

import 'package:mituyo_app2/main.dart';

void main() {
  testWidgets('Marketplace displays products', (WidgetTester tester) async {
    await tester.pumpWidget(const MituyoApp());

    expect(find.text('Mituyo Marketplace'), findsOneWidget);
    expect(find.text('Wireless Earbuds'), findsOneWidget);
    expect(find.text('Add to Cart'), findsWidgets);
  });
}
