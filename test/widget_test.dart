import 'package:flutter_test/flutter_test.dart';
import 'package:fmap4/main.dart';

void main() {
  testWidgets('Fmap4App 啟動煙霧測試', (WidgetTester tester) async {
    await tester.pumpWidget(const Fmap4App());
    expect(find.text('沉浸式 3D 導覽'), findsWidgets);
  });
}
