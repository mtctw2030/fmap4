// 啟動煙霧測試：確認 App 能正常建立並顯示標題
// 若 Fmap4App 型別不合，多半是套件未更新，先跑 flutter pub get
import 'package:flutter_test/flutter_test.dart';
import 'package:fmap4/main.dart';

void main() {
  testWidgets('Fmap4App 啟動煙霧測試', (WidgetTester tester) async {
    // 建立整個 App 畫面
    await tester.pumpWidget(const Fmap4App());
    // 標題文字有出現，代表啟動成功
    expect(find.text('沉浸式 3D 導覽'), findsWidgets);
  });
}
