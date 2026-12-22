import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'map3d_view.dart';

/// 行動裝置／桌面原生平台使用的 3D 地圖控制器（基於 webview_flutter）
class MobileMap3DController implements Map3DController {
  final WebViewController _controller;

  MobileMap3DController(this._controller);

  Future<void> _runJs(String script) async {
    try {
      await _controller.runJavaScript(script);
    } catch (_) {}
  }

  @override
  Future<void> initMap(
    String apiKey,
    Map<String, dynamic> initialCam,
    List<Map<String, dynamic>> landmarks,
    String mapMode,
  ) async {
    final keyJson = jsonEncode(apiKey);
    final camJson = jsonEncode(initialCam);
    final markersJson = jsonEncode(landmarks);
    await _runJs(
      'if (window.initMap3D) { window.initMap3D($keyJson, $camJson, $markersJson, "$mapMode"); }',
    );
  }

  @override
  Future<void> setCityMarkers(List<Map<String, dynamic>> landmarks) async {
    await _runJs('if (window.setCityMarkers) { window.setCityMarkers(${jsonEncode(landmarks)}); }');
  }

  @override
  Future<void> flyCameraTo(
    double lat,
    double lng,
    double altitude,
    double range,
    double tilt,
    double heading,
    int durationMs,
  ) async {
    await _runJs(
      'if (window.flyCameraTo) { window.flyCameraTo($lat, $lng, $altitude, $range, $tilt, $heading, $durationMs); }',
    );
  }

  @override
  Future<void> startOrbit(
    double lat,
    double lng,
    double altitude,
    double range,
    double tilt,
    double heading,
    int direction,
    double speed,
  ) async {
    await _runJs(
      'if (window.startOrbit) { window.startOrbit($lat, $lng, $altitude, $range, $tilt, $heading, $direction, $speed); }',
    );
  }

  @override
  Future<void> stopOrbit() async {
    await _runJs('if (window.stopOrbit) { window.stopOrbit(); }');
  }

  @override
  Future<void> setMapMode(String mode) async {
    await _runJs('if (window.setMapMode) { window.setMapMode("$mode"); }');
  }

  @override
  void dispose() {}
}

/// 行動裝置／桌面平台 3D 地圖元件
class PlatformMap3DView extends StatefulWidget {
  final void Function(Map3DController controller) onControllerCreated;
  final void Function(String rawJson) onMessage;

  const PlatformMap3DView({
    super.key,
    required this.onControllerCreated,
    required this.onMessage,
  });

  @override
  State<PlatformMap3DView> createState() => _PlatformMap3DViewState();
}

class _PlatformMap3DViewState extends State<PlatformMap3DView> {
  late final WebViewController _webController;
  late final MobileMap3DController _bridge;

  @override
  void initState() {
    super.initState();
    _webController = WebViewController();
    _initWebView();

    _bridge = MobileMap3DController(_webController);
    widget.onControllerCreated(_bridge);
  }

  /// 安全初始化 WebView（相容 iOS、Android 與 macOS WKWebView）
  Future<void> _initWebView() async {
    try {
      await _webController.setJavaScriptMode(JavaScriptMode.unrestricted);
    } catch (e) {
      debugPrint('[Map3D] setJavaScriptMode skipped: $e');
    }
    try {
      await _webController.setBackgroundColor(const Color(0xFF0F172A));
    } catch (e) {
      debugPrint('[Map3D] setBackgroundColor skipped: $e');
    }
    try {
      await _webController.setOnConsoleMessage((msg) {
        debugPrint('[Map3D JS ${msg.level.name}] ${msg.message}');
      });
    } catch (_) {}
    try {
      await _webController.addJavaScriptChannel(
        'FlutterBridge',
        onMessageReceived: (msg) => widget.onMessage(msg.message),
      );
    } catch (e) {
      debugPrint('[Map3D] addJavaScriptChannel error: $e');
    }
    try {
      await _webController.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (url) {
            debugPrint('[Map3D] onPageFinished: $url');
            widget.onMessage(jsonEncode({'type': 'engineLoaded'}));
          },
          onWebResourceError: (err) {
            debugPrint(
              '[Map3D] onWebResourceError: ${err.errorCode} ${err.description} (${err.url})',
            );
          },
        ),
      );
    } catch (e) {
      debugPrint('[Map3D] setNavigationDelegate error: $e');
    }

    await _loadLocalMapHtml();
  }

  /// 載入本地 3D 地圖 HTML 並指定 baseUrl，讓行動／桌面端 WebView 帶上符合金鑰網站限制的 Referer
  Future<void> _loadLocalMapHtml() async {
    try {
      final html = await rootBundle.loadString('assets/map3d.html');
      await _webController.loadHtmlString(
        html,
        baseUrl: 'https://mtctw2030.github.io/fmap4/',
      );
    } catch (e) {
      debugPrint('[Map3D] _loadLocalMapHtml error: $e');
    }
  }

  @override
  void dispose() {
    _bridge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _webController);
  }
}
