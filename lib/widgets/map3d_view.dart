import 'package:material_ui/material_ui.dart';
import 'map3d_view_mobile.dart'
    if (dart.library.js_interop) 'map3d_view_web.dart' as impl;

/// 跨平台 3D 地圖控制介面（同時相容 Chrome Web 與行動裝置平台）
abstract class Map3DController {
  /// 初始化 3D 地圖實例與初始地標
  Future<void> initMap(
    String apiKey,
    Map<String, dynamic> initialCam,
    List<Map<String, dynamic>> landmarks,
    String mapMode,
  );

  /// 更新地圖上的 3D 地標標記
  Future<void> setCityMarkers(List<Map<String, dynamic>> landmarks);

  /// 飛往指定 3D 攝影機視角
  Future<void> flyCameraTo(
    double lat,
    double lng,
    double altitude,
    double range,
    double tilt,
    double heading,
    int durationMs,
  );

  /// 開始以指定目標為中心進行 3D 環繞旋轉
  Future<void> startOrbit(
    double lat,
    double lng,
    double altitude,
    double range,
    double tilt,
    double heading,
    int direction,
    double speed,
  );

  /// 停止環繞旋轉
  Future<void> stopOrbit();

  /// 切換底圖模式（HYBRID / SATELLITE / ROADMAP）
  Future<void> setMapMode(String mode);

  /// 釋放資源
  void dispose();
}

/// 跨平台 3D 實景地圖檢視元件
class Map3DView extends StatelessWidget {
  final void Function(Map3DController controller) onControllerCreated;
  final void Function(String rawJson) onMessage;

  const Map3DView({
    super.key,
    required this.onControllerCreated,
    required this.onMessage,
  });

  @override
  Widget build(BuildContext context) {
    return impl.PlatformMap3DView(
      onControllerCreated: onControllerCreated,
      onMessage: onMessage,
    );
  }
}
