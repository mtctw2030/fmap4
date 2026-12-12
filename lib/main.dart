import 'package:material_ui/material_ui.dart';
import 'pages/tour_home_page.dart';

/// 應用程式進入點
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Fmap4App());
}

/// 城市沉浸式 3D 導覽 Flutter 根元件
class Fmap4App extends StatelessWidget {
  const Fmap4App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '城市沉浸式 3D 導覽',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.cyan,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.cyan,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const TourHomePage(),
    );
  }
}
