import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/cities_data.dart';
import '../models/landmark.dart';
import '../services/places_service.dart';
import '../widgets/api_key_dialog.dart';
import '../widgets/intro_splash_overlay.dart';
import '../widgets/map3d_view.dart';
import '../widgets/places_explorer_sheet.dart';
import '../widgets/yuyuan_helper.dart';

/// 導覽清單模式：城市預設景點 / 使用者收藏景點 / 兩者合併
enum PlacesListMode { city, preferred, combined }

/// 環繞旋轉模式：停止 / 順時針右轉 / 逆時針左轉
enum RotationMode { none, right, left }

/// 攝影機視角模式：中心目標俯瞰 / 第一人稱高空視角
enum CameraViewMode { center, cameraPosition }

/// 底圖圖層模式：混合圖層 / 衛星圖層 / 道路圖層
enum MapLayerMode { hybrid, satellite, roadmap }

/// 主頁面：城市沉浸式 3D 實景導覽（Flutter 版）
class TourHomePage extends StatefulWidget {
  const TourHomePage({super.key});

  @override
  State<TourHomePage> createState() => _TourHomePageState();
}

class _TourHomePageState extends State<TourHomePage> {
  // === 儲存鍵值常數 ===
  static const String _prefKeyApiKey = 'gmp_custom_api_key';
  static const String _prefKeySavedPlaces = 'preferred_places_v1';
  static const String _prefKeyTheme = 'immersive_tour_theme';

  // === 核心控制器與狀態 ===
  Map3DController? _mapController;
  bool _engineLoaded = false;
  bool _prefsLoaded = false;
  bool _initSent = false;
  bool _isMapReady = false;
  bool _showIntroSplash = true;
  bool _authFailed = false;
  late String _apiKey = defaultGoogleMapsApiKey;
  bool _isCustomKey = false;

  // === 城市與景點狀態 ===
  String _selectedCityId = defaultCityId;
  Landmark? _activeLandmark;
  List<Landmark> _preferredPlaces = [];
  PlacesListMode _placesListMode = PlacesListMode.city;

  // === 導覽、飛行與攝影機控制狀態 ===
  bool _isTouring = false;
  int _tourIndex = 0;
  Timer? _tourTimer;
  RotationMode _rotationMode = RotationMode.none;
  bool _forceNorth = false;
  CameraViewMode _cameraViewMode = CameraViewMode.center;
  double _tourSpeed = 1.0;
  MapLayerMode _mapMode = MapLayerMode.hybrid;

  // === UI 介面狀態 ===
  bool _isDarkTheme = true;
  bool _showPlaceInfo = false;
  bool _showFullPlaceDetails = false;
  bool _showLandingBanner = true;

  // === 地點搜尋狀態 ===
  bool _isSearchExpanded = false;
  final TextEditingController _searchController = TextEditingController();
  List<PlaceSuggestion> _searchSuggestions = [];
  Timer? _searchDebounce;
  bool _isSearching = false;
  final Map<String, String> _placePhotoUrls = {};

  CityConfig get _selectedCity => getCityConfig(_selectedCityId);

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  @override
  void dispose() {
    _tourTimer?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  /// 從本地儲存載入使用者設定（API Key、收藏景點、主題）
  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedKey = prefs.getString(_prefKeyApiKey) ?? '';
    final savedTheme = prefs.getString(_prefKeyTheme);
    final savedPlacesRaw = prefs.getString(_prefKeySavedPlaces);

    List<Landmark> loadedPlaces = [];
    if (savedPlacesRaw != null && savedPlacesRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(savedPlacesRaw) as List<dynamic>;
        loadedPlaces = decoded
            .map((e) => Landmark.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      if (savedKey.trim().isNotEmpty) {
        _apiKey = savedKey.trim();
        _isCustomKey = true;
      } else {
        _apiKey = defaultGoogleMapsApiKey;
        _isCustomKey = false;
      }
      if (savedTheme != null) {
        _isDarkTheme = savedTheme == 'dark';
      }
      _preferredPlaces = loadedPlaces;
      _prefsLoaded = true;
    });
    if (_engineLoaded && !_initSent) {
      _initializeMap3DInWebView();
    }
  }

  /// 呼叫 HTML 內的 window.initMap3D 載入當前城市的 3D 地圖與地標
  Future<void> _initializeMap3DInWebView() async {
    if (_mapController == null) return;
    _initSent = true;
    await _mapController!.initMap(
      _apiKey,
      _selectedCity.initialCam.toMap3DJson(),
      _selectedCity.landmarks.map((e) => e.toJson()).toList(),
      _mapModeToString(_mapMode),
    );
  }

  /// 處理來自 3D 地圖 JS 引擎的事件通知
  void _handleJsMessage(String raw) {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final type = data['type']?.toString();
      if (!mounted) return;

      switch (type) {
        case 'engineLoaded':
          _engineLoaded = true;
          if (_prefsLoaded && !_initSent) {
            _initializeMap3DInWebView();
          }
          break;
        case 'mapReady':
          setState(() {
            _isMapReady = true;
            _authFailed = false;
          });
          break;
        case 'authFailure':
          debugPrint('[Map3D] authFailure');
          setState(() => _authFailed = true);
          break;
        case 'scriptError':
        case 'initError':
          debugPrint('[Map3D] $type: ${data['message']}');
          setState(() => _authFailed = true);
          break;
        case 'markerClick':
          final id = data['id']?.toString();
          if (id != null) {
            final found = _selectedCity.landmarks.where((l) => l.id == id);
            if (found.isNotEmpty) {
              _selectAndFlyToLandmark(found.first);
            }
          }
          break;
        case 'userInteract':
          if (_isTouring || _rotationMode != RotationMode.none) {
            _stopTour();
            setState(() => _rotationMode = RotationMode.none);
          }
          break;
      }
    } catch (_) {}
  }

  String _mapModeToString(MapLayerMode mode) {
    switch (mode) {
      case MapLayerMode.hybrid:
        return 'HYBRID';
      case MapLayerMode.satellite:
        return 'SATELLITE';
      case MapLayerMode.roadmap:
        return 'ROADMAP';
    }
  }

  /// 取得目前導覽模式對應的景點清單
  List<Landmark> get _currentTourList {
    switch (_placesListMode) {
      case PlacesListMode.city:
        return _selectedCity.landmarks;
      case PlacesListMode.preferred:
        return _preferredPlaces;
      case PlacesListMode.combined:
        final ids = _selectedCity.landmarks.map((e) => e.id).toSet();
        return [
          ..._selectedCity.landmarks,
          ..._preferredPlaces.where((p) => !ids.contains(p.id)),
        ];
    }
  }

  /// 飛往指定景點並展開詳細資訊卡
  void _selectAndFlyToLandmark(Landmark landmark, {bool keepTour = false}) {
    if (!keepTour && _isTouring) {
      _stopTour();
    }
    setState(() {
      _showLandingBanner = false;
      _activeLandmark = landmark;
      _showPlaceInfo = true;
    });
    _loadLandmarkPhoto(landmark);

    final prev = _activeLandmark;
    final distKm = prev != null
        ? getHaversineDistanceKm(prev.lat, prev.lng, landmark.lat, landmark.lng)
        : 1.5;
    final durationMs = getFlightDurationMillis(distKm, speedMultiplier: _tourSpeed);

    final heading = _forceNorth ? 0.0 : landmark.camHeading;
    final tilt = _cameraViewMode == CameraViewMode.cameraPosition ? 78.0 : landmark.camTilt;
    final range = _cameraViewMode == CameraViewMode.cameraPosition
        ? (landmark.camRange * 0.45).clamp(250.0, 900.0)
        : landmark.camRange;

    _mapController?.flyCameraTo(
      landmark.lat,
      landmark.lng,
      landmark.altitude,
      range,
      tilt,
      heading,
      durationMs,
    );

    if (_rotationMode != RotationMode.none) {
      Future.delayed(Duration(milliseconds: durationMs + 150), () {
        if (mounted && _activeLandmark?.id == landmark.id && _rotationMode != RotationMode.none) {
          _applyOrbit(_rotationMode, landmark);
        }
      });
    }
  }

  /// 動態載入景點對應的 Google Maps 內建實景照片
  Future<void> _loadLandmarkPhoto(Landmark landmark) async {
    if (_placePhotoUrls.containsKey(landmark.id)) return;
    if (landmark.image != null && landmark.image!.startsWith('http')) {
      _placePhotoUrls[landmark.id] = landmark.image!;
      return;
    }
    final url = await PlacesService.fetchLandmarkPhotoUrl(
      landmark: landmark,
      apiKey: _apiKey,
    );
    if (!mounted || url == null || url.isEmpty) return;
    setState(() {
      _placePhotoUrls[landmark.id] = url;
    });
  }

  /// 建構景點圖片（優先使用 Google Maps 實景照片，找不到或載入失敗時退回本地圖片或預設圖示）
  Widget _buildLandmarkImage(
    Landmark lm, {
    required double width,
    required double height,
    required double glyphSize,
    required BoxDecoration fallbackDecoration,
  }) {
    Widget buildFallback() {
      if (lm.image != null && !lm.image!.startsWith('http')) {
        return Image.asset(
          lm.image!,
          width: width,
          height: height,
          fit: BoxFit.cover,
        );
      }
      return Container(
        width: width,
        height: height,
        decoration: fallbackDecoration,
        alignment: Alignment.center,
        child: Text(lm.glyph, style: TextStyle(fontSize: glyphSize)),
      );
    }

    final networkUrl = _placePhotoUrls[lm.id] ??
        (lm.image != null && lm.image!.startsWith('http') ? lm.image : null);
    if (networkUrl != null) {
      return Image.network(
        networkUrl,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => buildFallback(),
      );
    }
    return buildFallback();
  }

  /// 重設視角至目前城市的 3D 總覽俯瞰角度
  void _flyToOverview() {
    _stopTour();
    setState(() {
      _rotationMode = RotationMode.none;
      _activeLandmark = null;
      _showPlaceInfo = false;
    });
    final cam = _selectedCity.initialCam;
    _mapController?.flyCameraTo(
      cam.lat,
      cam.lng,
      cam.altitude,
      cam.range,
      cam.tilt,
      _forceNorth ? 0 : cam.heading,
      2500,
    );
  }

  /// 切換城市並重新設定地圖標記與總覽鏡頭
  void _selectCity(String cityId) {
    if (cityId == _selectedCityId) return;
    _stopTour();
    setState(() {
      _selectedCityId = cityId;
      _activeLandmark = null;
      _showPlaceInfo = false;
      _showLandingBanner = false;
      _rotationMode = RotationMode.none;
    });
    final city = _selectedCity;
    final cam = city.initialCam;
    _mapController?.setCityMarkers(
      city.landmarks.map((e) => e.toJson()).toList(),
    );
    _mapController?.flyCameraTo(
      cam.lat,
      cam.lng,
      cam.altitude,
      cam.range,
      cam.tilt,
      cam.heading,
      2200,
    );
  }

  /// 開始自動導覽（依序飛往清單中的景點並停留）
  void _startTour({int startIndex = 0}) {
    final list = _currentTourList;
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('目前清單沒有景點可導覽喔！')),
      );
      return;
    }

    _tourTimer?.cancel();
    final safeIdx = startIndex % list.length;
    setState(() {
      _showLandingBanner = false;
      _isTouring = true;
      _tourIndex = safeIdx;
    });

    _playTourStep(safeIdx);
  }

  void _playTourStep(int idx) {
    final list = _currentTourList;
    if (!_isTouring || list.isEmpty) return;

    final target = list[idx % list.length];
    final prev = _activeLandmark;
    final distKm = prev != null
        ? getHaversineDistanceKm(prev.lat, prev.lng, target.lat, target.lng)
        : 1.5;
    final flightMs = getFlightDurationMillis(distKm, speedMultiplier: _tourSpeed);

    _selectAndFlyToLandmark(target, keepTour: true);

    // 飛抵景點後自動稍微環繞展示，接著繼續前往下一站
    final dwellMs = (5500 / _tourSpeed).round();
    _tourTimer = Timer(Duration(milliseconds: flightMs), () {
      if (!mounted || !_isTouring) return;
      _applyOrbit(RotationMode.right, target);

      _tourTimer = Timer(Duration(milliseconds: dwellMs), () {
        if (!mounted || !_isTouring) return;
        final nextIdx = (idx + 1) % list.length;
        setState(() => _tourIndex = nextIdx);
        _playTourStep(nextIdx);
      });
    });
  }

  /// 停止自動導覽與鏡頭環繞
  void _stopTour() {
    _tourTimer?.cancel();
    _tourTimer = null;
    if (_isTouring) {
      setState(() => _isTouring = false);
    }
    _mapController?.stopOrbit();
  }

  /// 上一個景點
  void _handlePrev() {
    final list = _currentTourList;
    if (list.isEmpty) return;
    final currentIdx = _activeLandmark != null
        ? list.indexWhere((l) => l.id == _activeLandmark!.id)
        : 0;
    final prevIdx = currentIdx <= 0 ? list.length - 1 : currentIdx - 1;
    _selectAndFlyToLandmark(list[prevIdx]);
  }

  /// 下一個景點
  void _handleNext() {
    final list = _currentTourList;
    if (list.isEmpty) return;
    final currentIdx = _activeLandmark != null
        ? list.indexWhere((l) => l.id == _activeLandmark!.id)
        : -1;
    final nextIdx = (currentIdx + 1) % list.length;
    _selectAndFlyToLandmark(list[nextIdx]);
  }

  /// 套用或停止 3D 環繞旋轉
  void _applyOrbit(RotationMode mode, Landmark? target) {
    if (mode == RotationMode.none) {
      _mapController?.stopOrbit();
      return;
    }
    final lat = target?.lat ?? _selectedCity.initialCam.lat;
    final lng = target?.lng ?? _selectedCity.initialCam.lng;
    final alt = target?.altitude ?? 0.0;
    final range = target?.camRange ?? _selectedCity.initialCam.range;
    final tilt = target?.camTilt ?? _selectedCity.initialCam.tilt;
    final heading = target?.camHeading ?? 0.0;
    final dir = mode == RotationMode.right ? 1 : -1;
    _mapController?.startOrbit(
      lat,
      lng,
      alt,
      range,
      tilt,
      heading,
      dir,
      _tourSpeed,
    );
  }

  void _toggleOrbit() {
    final next = _rotationMode == RotationMode.none
        ? RotationMode.right
        : _rotationMode == RotationMode.right
            ? RotationMode.left
            : RotationMode.none;
    setState(() => _rotationMode = next);
    _applyOrbit(next, _activeLandmark);
  }

  void _toggleForceNorth() {
    setState(() => _forceNorth = !_forceNorth);
    if (_activeLandmark != null) {
      _selectAndFlyToLandmark(_activeLandmark!);
    } else {
      _flyToOverview();
    }
  }

  void _toggleCameraViewMode() {
    setState(() {
      _cameraViewMode = _cameraViewMode == CameraViewMode.center
          ? CameraViewMode.cameraPosition
          : CameraViewMode.center;
    });
    if (_activeLandmark != null) {
      _selectAndFlyToLandmark(_activeLandmark!);
    }
  }

  void _cycleTourSpeed() {
    setState(() {
      _tourSpeed = _tourSpeed == 1.0 ? 1.5 : (_tourSpeed == 1.5 ? 2.0 : 1.0);
    });
  }

  void _cycleMapMode() {
    setState(() {
      _mapMode = _mapMode == MapLayerMode.hybrid
          ? MapLayerMode.satellite
          : _mapMode == MapLayerMode.satellite
              ? MapLayerMode.roadmap
              : MapLayerMode.hybrid;
    });
    _mapController?.setMapMode(_mapModeToString(_mapMode));
  }

  Future<void> _toggleTheme() async {
    final next = !_isDarkTheme;
    setState(() => _isDarkTheme = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKeyTheme, next ? 'dark' : 'light');
  }

  bool _isPlacePreferred(Landmark? lm) {
    if (lm == null) return false;
    return _preferredPlaces.any((p) => p.id == lm.id || p.placeId == lm.placeId);
  }

  Future<void> _togglePreferred(Landmark lm) async {
    final exists = _isPlacePreferred(lm);
    final updated = List<Landmark>.from(_preferredPlaces);
    if (exists) {
      updated.removeWhere((p) => p.id == lm.id || p.placeId == lm.placeId);
    } else {
      updated.add(lm);
    }
    setState(() => _preferredPlaces = updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefKeySavedPlaces,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _clearPreferred() async {
    setState(() => _preferredPlaces = []);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKeySavedPlaces);
  }

  /// 處理地點搜尋輸入（含防抖動 350ms）
  void _onSearchChanged(String val) {
    _searchDebounce?.cancel();
    if (val.trim().isEmpty) {
      setState(() => _searchSuggestions = []);
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () async {
      setState(() => _isSearching = true);
      final results = await PlacesService.autocomplete(
        query: val,
        apiKey: _apiKey,
        biasLat: _selectedCity.initialCam.lat,
        biasLng: _selectedCity.initialCam.lng,
      );
      if (!mounted) return;
      setState(() {
        _searchSuggestions = results;
        _isSearching = false;
      });
    });
  }

  Future<void> _onSelectSearchSuggestion(PlaceSuggestion s) async {
    setState(() {
      _isSearchExpanded = false;
      _searchSuggestions = [];
      _searchController.clear();
    });
    final lm = await PlacesService.fetchPlaceDetail(
      placeId: s.placeId,
      apiKey: _apiKey,
    );
    if (lm != null && mounted) {
      _selectAndFlyToLandmark(lm);
    }
  }

  void _openApiKeyDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => PointerInterceptor(
        child: ApiKeyDialog(
          currentKey: _apiKey,
        isCustomKey: _isCustomKey,
        authFailed: _authFailed,
        onSave: (newKey) async {
          final prefs = await SharedPreferences.getInstance();
          if (newKey.isEmpty) {
            await prefs.remove(_prefKeyApiKey);
            setState(() {
              _apiKey = defaultGoogleMapsApiKey;
              _isCustomKey = false;
            });
          } else {
            await prefs.setString(_prefKeyApiKey, newKey);
            setState(() {
              _apiKey = newKey;
              _isCustomKey = true;
            });
          }
          _initializeMap3DInWebView();
        },
        onReset: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(_prefKeyApiKey);
          setState(() {
            _apiKey = defaultGoogleMapsApiKey;
            _isCustomKey = false;
          });
          _initializeMap3DInWebView();
        },
        ),
      ),
    );
  }

  void _openExplorerSheet({int initialTab = 1}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PointerInterceptor(
        child: PlacesExplorerSheet(
        selectedCity: _selectedCity,
        cityLandmarks: _selectedCity.landmarks,
        preferredPlaces: _preferredPlaces,
        isDark: _isDarkTheme,
        initialTab: initialTab,
        onSelectLandmark: (lm) => _selectAndFlyToLandmark(lm),
        onRemovePreferred: (lm) => _togglePreferred(lm),
        onClearPreferred: _clearPreferred,
        onStartPreferredTour: () {
          setState(() => _placesListMode = PlacesListMode.preferred);
          _startTour(startIndex: 0);
        },
        onStartCombinedTour: () {
          setState(() => _placesListMode = PlacesListMode.combined);
          _startTour(startIndex: 0);
        },
        onStartCityTour: () {
          setState(() => _placesListMode = PlacesListMode.city);
          _startTour(startIndex: 0);
        },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final panelBg = _isDarkTheme
        ? const Color(0xFF1A1C1E).withValues(alpha: 0.92)
        : Colors.white.withValues(alpha: 0.94);
    final panelText = _isDarkTheme ? Colors.white : const Color(0xFF1E293B);
    final panelSubText = _isDarkTheme ? Colors.grey.shade400 : Colors.grey.shade600;
    final panelBorder = _isDarkTheme
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.grey.shade300;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Stack(
        children: [
          // 1. 全螢幕 3D 實景地圖畫布（跨平台支援 Chrome Web 與行動端）
          Positioned.fill(
            child: Map3DView(
              onControllerCreated: (ctrl) => _mapController = ctrl,
              onMessage: _handleJsMessage,
            ),
          ),

          // 地圖尚未準備好時的載入中提示
          if (!_isMapReady)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.72),
                  alignment: Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.cyanAccent),
                      SizedBox(height: 12),
                      Text(
                        '正在載入 3D 立體地球地圖...',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 2. 頂部懸浮導覽列（品牌標題、城市切換、地點搜尋、重設視角、API Key）
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 12,
            right: 12,
            child: Center(
              child: PointerInterceptor(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: panelBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: panelBorder),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black38,
                            blurRadius: 16,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          // 地球圖示
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: Colors.cyan.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.public_rounded,
                              size: 16,
                              color: Colors.cyan,
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 標題（搜尋框展開時收合以留出空間）
                          if (!_isSearchExpanded) ...[
                            if (MediaQuery.of(context).size.width > 420) ...[
                              Text(
                                '沉浸式 3D 導覽',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: panelText,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                child: Text('|', style: TextStyle(color: panelSubText)),
                              ),
                            ],

                            // 城市切換下拉選單
                            PopupMenuButton<String>(
                              tooltip: '切換導覽城市',
                              onSelected: _selectCity,
                              color: _isDarkTheme ? const Color(0xFF1A1C1E) : Colors.white,
                              itemBuilder: (_) => citiesConfig.map((c) {
                                final isCurrent = c.id == _selectedCityId;
                                return PopupMenuItem<String>(
                                  value: c.id,
                                  child: PointerInterceptor(
                                    child: Row(
                                      children: [
                                        Text(c.flag, style: const TextStyle(fontSize: 16)),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '${c.name}（${c.country}）',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: isCurrent
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              color: isCurrent ? Colors.cyan : panelText,
                                            ),
                                          ),
                                        ),
                                        if (isCurrent)
                                          const Icon(Icons.check_rounded,
                                              size: 16, color: Colors.cyan),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.cyan.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(_selectedCity.flag),
                                    const SizedBox(width: 4),
                                    Text(
                                      _selectedCity.name,
                                      style: const TextStyle(
                                        color: Colors.cyan,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const Icon(Icons.keyboard_arrow_down_rounded,
                                        size: 16, color: Colors.cyan),
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(),
                          ],

                          // 搜尋框（點擊展開輸入）
                          if (_isSearchExpanded)
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                autofocus: true,
                                onChanged: _onSearchChanged,
                                style: TextStyle(fontSize: 13, color: panelText),
                                decoration: InputDecoration(
                                  hintText: '搜尋全球任何地點或景點...',
                                  hintStyle: TextStyle(fontSize: 12, color: panelSubText),
                                  border: InputBorder.none,
                                  isDense: true,
                                  prefixIcon: const Icon(Icons.search_rounded,
                                      size: 18, color: Colors.cyan),
                                  suffixIcon: IconButton(
                                    icon: Icon(Icons.close_rounded,
                                        size: 18, color: panelSubText),
                                    onPressed: () {
                                      setState(() {
                                        _isSearchExpanded = false;
                                        _searchSuggestions = [];
                                        _searchController.clear();
                                      });
                                    },
                                  ),
                                ),
                              ),
                            )
                          else
                            IconButton(
                              tooltip: '搜尋地點',
                              onPressed: () => setState(() => _isSearchExpanded = true),
                              icon: Icon(Icons.search_rounded, size: 20, color: panelText),
                            ),

                          // 重設視角按鈕
                          IconButton(
                            tooltip: '重設視角至城市總覽',
                            onPressed: _flyToOverview,
                            icon: const Icon(Icons.location_on_rounded,
                                size: 20, color: Colors.cyan),
                          ),

                          // API Key 設定按鈕（含連線狀態指示燈）
                          Stack(
                            children: [
                              IconButton(
                                tooltip: 'Google Maps API Key 設定',
                                onPressed: _openApiKeyDialog,
                                icon: const Icon(Icons.key_rounded,
                                    size: 19, color: Colors.blueAccent),
                              ),
                              Positioned(
                                top: 9,
                                right: 9,
                                child: Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _authFailed
                                        ? Colors.redAccent
                                        : (_apiKey.isNotEmpty
                                            ? const Color(0xFF10B981)
                                            : Colors.grey),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // 搜尋建議下拉結果
                    if (_isSearchExpanded &&
                        (_isSearching || _searchSuggestions.isNotEmpty))
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        constraints: const BoxConstraints(maxHeight: 240),
                        decoration: BoxDecoration(
                          color: panelBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: panelBorder),
                        ),
                        child: _isSearching
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: Center(
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                itemCount: _searchSuggestions.length,
                                separatorBuilder: (_, _) => Divider(
                                  height: 1,
                                  color: panelBorder,
                                ),
                                itemBuilder: (_, idx) {
                                  final s = _searchSuggestions[idx];
                                  return ListTile(
                                    dense: true,
                                    leading: const Icon(Icons.place_rounded,
                                        color: Colors.cyan, size: 18),
                                    title: Text(
                                      s.mainText,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: panelText,
                                      ),
                                    ),
                                    subtitle: s.secondaryText.isNotEmpty
                                        ? Text(
                                            s.secondaryText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 11, color: panelSubText),
                                          )
                                        : null,
                                    onTap: () => _onSelectSearchSuggestion(s),
                                  );
                                },
                              ),
                      ),
                  ],
                ),
                ),
              ),
            ),
          ),

          // 3. 置中首次歡迎導覽卡片
          if (_showLandingBanner && !_isTouring && _activeLandmark == null)
            Center(
              child: PointerInterceptor(
                child: Container(
                  width: 310,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(
                  color: panelBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: panelBorder),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black45,
                      blurRadius: 24,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: InkWell(
                        onTap: () => setState(() => _showLandingBanner = false),
                        child: Icon(Icons.close_rounded, size: 18, color: panelSubText),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_selectedCity.flag} ${_selectedCity.name} 3D 導覽',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: panelText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selectedCity.tagline,
                      style: TextStyle(fontSize: 12, color: panelSubText),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _startTour(startIndex: 0),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.cyan.shade600,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text(
                          '點擊開始 3D 導覽',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                ),
              ),
            ),

          // 4. 底部整合面板：景點詳細資訊卡 + 導覽操作列
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 12,
            left: 12,
            right: 12,
            child: Center(
              child: PointerInterceptor(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                child: Container(
                  decoration: BoxDecoration(
                    color: panelBg,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: panelBorder),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black45,
                        blurRadius: 20,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 上半部：景點詳細資訊卡片
                      if (_showPlaceInfo && _activeLandmark != null)
                        _buildPlaceInfoSection(
                          _activeLandmark!,
                          panelText,
                          panelSubText,
                          panelBorder,
                        ),

                      // 下半部：導覽控制按鈕列（支援橫向捲動以相容窄螢幕）
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Row(
                          children: [
                            // 上一個景點
                            _buildIconBtn(
                              icon: Icons.chevron_left_rounded,
                              tooltip: '上一個景點',
                              onTap: _handlePrev,
                              textColor: panelText,
                            ),
                            const SizedBox(width: 6),

                            // 導覽模式切換（城市 / 收藏 / 全部）
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: _isDarkTheme ? Colors.black26 : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildModePill(
                                    label: '🏛️ 城市',
                                    active: _placesListMode == PlacesListMode.city,
                                    activeColor: Colors.cyan.shade600,
                                    onTap: () => setState(
                                      () => _placesListMode = PlacesListMode.city,
                                    ),
                                  ),
                                  _buildModePill(
                                    label: _preferredPlaces.isEmpty
                                        ? '⭐ 收藏'
                                        : '⭐ 收藏 (${_preferredPlaces.length})',
                                    active: _placesListMode == PlacesListMode.preferred,
                                    activeColor: Colors.teal.shade600,
                                    onTap: () {
                                      setState(
                                        () => _placesListMode = PlacesListMode.preferred,
                                      );
                                      if (_preferredPlaces.isEmpty) {
                                        _openExplorerSheet(initialTab: 0);
                                      }
                                    },
                                  ),
                                  _buildModePill(
                                    label: '🌐 全部',
                                    active: _placesListMode == PlacesListMode.combined,
                                    activeColor: Colors.indigo.shade600,
                                    onTap: () => setState(
                                      () => _placesListMode = PlacesListMode.combined,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),

                            // 自動導覽／停止按鈕
                            FilledButton.icon(
                              onPressed: () {
                                if (_isTouring) {
                                  _stopTour();
                                } else {
                                  _startTour(startIndex: _tourIndex);
                                }
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: _isTouring
                                    ? Colors.redAccent.shade700
                                    : Colors.cyan.shade600,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                minimumSize: const Size(0, 34),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: Icon(
                                _isTouring
                                    ? Icons.stop_rounded
                                    : Icons.play_arrow_rounded,
                                size: 17,
                              ),
                              label: Text(
                                _isTouring ? '停止' : '導覽',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),

                            // 下一個景點
                            _buildIconBtn(
                              icon: Icons.chevron_right_rounded,
                              tooltip: '下一個景點',
                              onTap: _handleNext,
                              textColor: panelText,
                            ),
                            const SizedBox(width: 6),

                            // 資訊卡片顯示開關
                            _buildIconBtn(
                              icon: Icons.info_outline_rounded,
                              tooltip: _showPlaceInfo ? '隱藏景點資訊' : '顯示景點資訊',
                              active: _showPlaceInfo,
                              onTap: () {
                                if (_activeLandmark == null && !_showPlaceInfo) {
                                  final first = _selectedCity.landmarks.firstOrNull;
                                  if (first != null) {
                                    _selectAndFlyToLandmark(first);
                                    return;
                                  }
                                }
                                setState(() => _showPlaceInfo = !_showPlaceInfo);
                              },
                              textColor: panelText,
                            ),
                            const SizedBox(width: 6),

                            // 景點探索器按鈕
                            _buildIconBtn(
                              icon: Icons.bookmarks_outlined,
                              tooltip: '開啟景點探索器',
                              active: _preferredPlaces.isNotEmpty,
                              badge: _preferredPlaces.isNotEmpty
                                  ? '${_preferredPlaces.length}'
                                  : null,
                              onTap: () => _openExplorerSheet(
                                initialTab: _preferredPlaces.isNotEmpty ? 0 : 1,
                              ),
                              textColor: panelText,
                            ),
                            const SizedBox(width: 6),

                            // 環繞旋轉開關（關 -> 右 -> 左）
                            _buildIconBtn(
                              icon: _rotationMode == RotationMode.left
                                  ? Icons.rotate_left_rounded
                                  : Icons.rotate_right_rounded,
                              tooltip: '環繞旋轉切換（關 / 右轉 / 左轉）',
                              active: _rotationMode != RotationMode.none,
                              badge: _rotationMode == RotationMode.right
                                  ? '右'
                                  : _rotationMode == RotationMode.left
                                      ? '左'
                                      : '關',
                              onTap: _toggleOrbit,
                              textColor: panelText,
                            ),
                            const SizedBox(width: 6),

                            // 鎖定正北
                            _buildIconBtn(
                              icon: Icons.explore_rounded,
                              tooltip: _forceNorth ? '鎖定正北（已開啟）' : '鎖定正北（已關閉）',
                              active: _forceNorth,
                              onTap: _toggleForceNorth,
                              textColor: panelText,
                            ),
                            const SizedBox(width: 6),

                            // 視角模式（中心目標 / 第一人稱）
                            _buildIconBtn(
                              icon: _cameraViewMode == CameraViewMode.center
                                  ? Icons.center_focus_strong_rounded
                                  : Icons.visibility_rounded,
                              tooltip: _cameraViewMode == CameraViewMode.center
                                  ? '中心目標模式'
                                  : '第一人稱俯視模式',
                              active: _cameraViewMode == CameraViewMode.cameraPosition,
                              badge: _cameraViewMode == CameraViewMode.center ? '標' : '視',
                              onTap: _toggleCameraViewMode,
                              textColor: panelText,
                            ),
                            const SizedBox(width: 6),

                            // 飛行速度倍率
                            _buildTextChipBtn(
                              label: '${_tourSpeed == 1.0 ? '1' : _tourSpeed}x',
                              tooltip: '導覽飛行速度切換（1x / 1.5x / 2x）',
                              active: _tourSpeed != 1.0,
                              onTap: _cycleTourSpeed,
                              textColor: panelText,
                            ),
                            const SizedBox(width: 6),

                            // 底圖圖層模式
                            _buildIconBtn(
                              icon: _mapMode == MapLayerMode.hybrid
                                  ? Icons.layers_rounded
                                  : _mapMode == MapLayerMode.satellite
                                      ? Icons.satellite_alt_rounded
                                      : Icons.map_rounded,
                              tooltip: '切換底圖模式（混合 / 衛星 / 道路）',
                              onTap: _cycleMapMode,
                              textColor: panelText,
                            ),
                            const SizedBox(width: 6),

                            // 深淺色主題切換
                            _buildIconBtn(
                              icon: _isDarkTheme
                                  ? Icons.dark_mode_rounded
                                  : Icons.light_mode_rounded,
                              tooltip: _isDarkTheme ? '切換淺色主題' : '切換深色主題',
                              onTap: _toggleTheme,
                              textColor: panelText,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                ),
              ),
            ),
          ),

          // 5. 芋圓小幫手（右下角，點她看操作說明與常用地點）
          Positioned(
            right: 12,
            // 寬螢幕底部面板置中、角落是空的；窄螢幕面板滿版，
            // 小幫手抬高到面板上方，有景點資訊卡時再抬高一點
            bottom: MediaQuery.of(context).padding.bottom +
                (MediaQuery.of(context).size.width > 620
                    ? 12
                    : (_showPlaceInfo && _activeLandmark != null ? 196 : 84)),
            child: YuyuanHelper(
              cityName: _selectedCity.name,
              landmarks: _selectedCity.landmarks,
              isDarkTheme: _isDarkTheme,
              onSelectLandmark: _selectAndFlyToLandmark,
              onOverview: _flyToOverview,
              onStartTour: () => _startTour(startIndex: _tourIndex),
            ),
          ),

          // 啟動時動態縮放漸層開場動畫（3.5 秒後自然淡出呈現地圖）
          if (_showIntroSplash)
            IntroSplashOverlay(
              onFinished: () {
                if (mounted) {
                  setState(() => _showIntroSplash = false);
                }
              },
            ),
        ],
      ),
    );
  }

  /// 建構底部景點詳細資訊卡片（支援精簡與展開雙模式）
  Widget _buildPlaceInfoSection(
    Landmark lm,
    Color textColor,
    Color subTextColor,
    Color borderColor,
  ) {
    final isPreferred = _isPlacePreferred(lm);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_showFullPlaceDetails) ...[
            // 展開模式：大圖 + 詳細介紹 + 特色標籤
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: _buildLandmarkImage(
                    lm,
                    width: double.infinity,
                    height: 155,
                    glyphSize: 54,
                    fallbackDecoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF0F172A), Color(0xFF164E63)],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: _buildPlaceCardActions(lm, isPreferred),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(lm.glyph, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    lm.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.cyan.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    lm.category,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.cyan,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              lm.description,
              style: TextStyle(fontSize: 12, color: subTextColor, height: 1.45),
            ),
            if (lm.highlights.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: lm.highlights
                    .map(
                      (hl) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.cyan.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.cyan.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          '✨ $hl',
                          style: const TextStyle(fontSize: 10.5, color: Colors.cyan),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ] else ...[
            // 精簡模式：左側縮圖 + 中間文字 + 右上操作按鈕
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _buildLandmarkImage(
                    lm,
                    width: 68,
                    height: 68,
                    glyphSize: 28,
                    fallbackDecoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.cyan.withValues(alpha: 0.25),
                          Colors.indigo.withValues(alpha: 0.3),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${lm.glyph} ${lm.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                          ),
                          _buildPlaceCardActions(lm, isPreferred),
                        ],
                      ),
                      Text(
                        lm.category,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.cyan,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        lm.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: subTextColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlaceCardActions(Landmark lm, bool isPreferred) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _smallActionBtn(
          icon: _showFullPlaceDetails
              ? Icons.keyboard_arrow_down_rounded
              : Icons.keyboard_arrow_up_rounded,
          tooltip: _showFullPlaceDetails ? '收合卡片' : '展開詳細介紹',
          onTap: () => setState(() => _showFullPlaceDetails = !_showFullPlaceDetails),
        ),
        const SizedBox(width: 4),
        _smallActionBtn(
          icon: isPreferred ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
          tooltip: isPreferred ? '從收藏清單移除' : '加入收藏清單',
          activeColor: isPreferred ? Colors.tealAccent : null,
          onTap: () => _togglePreferred(lm),
        ),
        const SizedBox(width: 4),
        _smallActionBtn(
          icon: Icons.close_rounded,
          tooltip: '隱藏景點資訊',
          onTap: () => setState(() => _showPlaceInfo = false),
        ),
      ],
    );
  }

  Widget _smallActionBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color? activeColor,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: activeColor ?? Colors.white),
        ),
      ),
    );
  }

  Widget _buildModePill({
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: active ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.bold : FontWeight.w500,
            color: active ? Colors.white : Colors.grey.shade400,
          ),
        ),
      ),
    );
  }

  Widget _buildIconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    required Color textColor,
    bool active = false,
    String? badge,
  }) {
    return Tooltip(
      message: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: active
                    ? Colors.cyan.withValues(alpha: 0.2)
                    : (_isDarkTheme
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.grey.shade200),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: active ? Colors.cyan.withValues(alpha: 0.5) : Colors.transparent,
                ),
              ),
              child: Icon(
                icon,
                size: 18,
                color: active ? Colors.cyan : textColor,
              ),
            ),
          ),
          if (badge != null)
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: active ? Colors.cyan : Colors.grey.shade700,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTextChipBtn({
    required String label,
    required String tooltip,
    required VoidCallback onTap,
    required Color textColor,
    bool active = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? Colors.cyan.withValues(alpha: 0.2)
                : (_isDarkTheme
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.grey.shade200),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: active ? Colors.cyan : textColor,
            ),
          ),
        ),
      ),
    );
  }
}
