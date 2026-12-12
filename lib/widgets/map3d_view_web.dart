import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;
import 'map3d_view.dart';

/// Flutter Web（Chrome）平台使用的 3D 地圖控制器（透過 iframe postMessage 與 map3d.html 通訊）
class WebMap3DController implements Map3DController {
  final web.HTMLIFrameElement _iframe;

  WebMap3DController(this._iframe);

  void _post(Map<String, dynamic> payload) {
    final win = _iframe.contentWindow;
    if (win == null) return;
    win.postMessage(jsonEncode(payload).toJS, '*'.toJS);
  }

  @override
  Future<void> initMap(
    String apiKey,
    Map<String, dynamic> initialCam,
    List<Map<String, dynamic>> landmarks,
    String mapMode,
  ) async {
    _post({
      'action': 'initMap3D',
      'apiKey': apiKey,
      'initialCam': initialCam,
      'landmarks': landmarks,
      'mapMode': mapMode,
    });
  }

  @override
  Future<void> setCityMarkers(List<Map<String, dynamic>> landmarks) async {
    _post({
      'action': 'setCityMarkers',
      'landmarks': landmarks,
    });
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
    _post({
      'action': 'flyCameraTo',
      'lat': lat,
      'lng': lng,
      'altitude': altitude,
      'range': range,
      'tilt': tilt,
      'heading': heading,
      'durationMs': durationMs,
    });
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
    _post({
      'action': 'startOrbit',
      'lat': lat,
      'lng': lng,
      'altitude': altitude,
      'range': range,
      'tilt': tilt,
      'heading': heading,
      'direction': direction,
      'speed': speed,
    });
  }

  @override
  Future<void> stopOrbit() async {
    _post({'action': 'stopOrbit'});
  }

  @override
  Future<void> setMapMode(String mode) async {
    _post({'action': 'setMapMode', 'mode': mode});
  }

  @override
  void dispose() {}
}

/// Flutter Web 平台 3D 地圖元件（使用 HtmlElementView 內嵌原生 iframe）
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
  static int _viewIdCounter = 0;
  late final String _viewType;
  late final web.HTMLIFrameElement _iframe;
  late final WebMap3DController _bridge;
  late final JSFunction _messageListener;

  @override
  void initState() {
    super.initState();
    _viewIdCounter++;
    _viewType = 'fmap4-map3d-iframe-$_viewIdCounter';

    _iframe = (web.document.createElement('iframe') as web.HTMLIFrameElement)
      ..src = 'assets/assets/map3d.html'
      ..style.border = 'none'
      ..style.width = '100%'
      ..style.height = '100%'
      ..allow = 'geolocation; accelerometer; gyroscope';

    // 註冊 PlatformView 工廠以供 HtmlElementView 渲染
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _iframe,
    );

    // 監聽來自 iframe (map3d.html) 的 postMessage 訊息
    _messageListener = ((web.Event event) {
      final msgEvent = event as web.MessageEvent;
      final data = msgEvent.data;
      if (data.isA<JSString>()) {
        widget.onMessage((data as JSString).toDart);
      }
    }).toJS;
    web.window.addEventListener('message', _messageListener);

    _bridge = WebMap3DController(_iframe);
    widget.onControllerCreated(_bridge);
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', _messageListener);
    _bridge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
