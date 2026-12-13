import 'dart:convert';
import 'dart:math' as math;

/// 景點（Landmark）資料模型，對應 Web 版 Landmark 介面
class Landmark {
  final String id;
  final String name;
  final String placeId;
  final double lat;
  final double lng;
  final double altitude; // 攝影機聚焦目標高度（公尺）
  final double markerAltitude; // 標記高於 3D 網格的距離（公尺）
  final double heading; // 目標方位角（度）
  final double tilt; // 目標俯仰角（度）
  final double camAltitude; // 攝影機高度（公尺）
  final double camRange; // 攝影機距離（公尺）
  final double camTilt; // 攝影機傾角（度）
  final double camHeading; // 攝影機方位角（度）
  final String category; // 景點分類
  final String description; // 景點介紹
  final List<String> highlights; // 特色亮點標籤
  final String glyph; // 表情圖示
  final String? image; // 本地或網路實景照片路徑

  const Landmark({
    required this.id,
    required this.name,
    required this.placeId,
    required this.lat,
    required this.lng,
    this.altitude = 50,
    this.markerAltitude = 15,
    this.heading = 0,
    this.tilt = 56,
    this.camAltitude = 180,
    this.camRange = 800,
    this.camTilt = 56,
    this.camHeading = 0,
    required this.category,
    required this.description,
    this.highlights = const [],
    this.glyph = '📍',
    this.image,
  });

  /// 轉換為 JSON Map 以利儲存於 SharedPreferences 或傳送給 3D 地圖引擎
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'placeId': placeId,
        'lat': lat,
        'lng': lng,
        'altitude': altitude,
        'markerAltitude': markerAltitude,
        'heading': heading,
        'tilt': tilt,
        'camAltitude': camAltitude,
        'camRange': camRange,
        'camTilt': camTilt,
        'camHeading': camHeading,
        'category': category,
        'description': description,
        'highlights': highlights,
        'glyph': glyph,
        'image': image,
      };

  /// 從 JSON Map 還原 Landmark 物件
  factory Landmark.fromJson(Map<String, dynamic> json) {
    return Landmark(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      placeId: json['placeId']?.toString() ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      altitude: (json['altitude'] as num?)?.toDouble() ?? 50.0,
      markerAltitude: (json['markerAltitude'] as num?)?.toDouble() ?? 15.0,
      heading: (json['heading'] as num?)?.toDouble() ?? 0.0,
      tilt: (json['tilt'] as num?)?.toDouble() ?? 56.0,
      camAltitude: (json['camAltitude'] as num?)?.toDouble() ?? 180.0,
      camRange: (json['camRange'] as num?)?.toDouble() ?? 800.0,
      camTilt: (json['camTilt'] as num?)?.toDouble() ?? 56.0,
      camHeading: (json['camHeading'] as num?)?.toDouble() ?? 0.0,
      category: json['category']?.toString() ?? '景點',
      description: json['description']?.toString() ?? '',
      highlights: (json['highlights'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      glyph: json['glyph']?.toString() ?? '📍',
      image: json['image']?.toString(),
    );
  }
}

/// 城市初始攝影機視角設定
class CameraPose {
  final double lat;
  final double lng;
  final double altitude;
  final double range;
  final double tilt;
  final double heading;

  const CameraPose({
    required this.lat,
    required this.lng,
    this.altitude = 0,
    required this.range,
    required this.tilt,
    this.heading = 0,
  });

  Map<String, dynamic> toMap3DJson() => {
        'center': {'lat': lat, 'lng': lng, 'altitude': altitude},
        'range': range,
        'tilt': tilt,
        'heading': heading,
      };
}

/// 城市設定模型（包含城市基本資訊、初始 3D 總覽視角與地標清單）
class CityConfig {
  final String id;
  final String name;
  final String country;
  final String flag;
  final String tagline;
  final CameraPose initialCam;
  final List<Landmark> landmarks;

  const CityConfig({
    required this.id,
    required this.name,
    required this.country,
    required this.flag,
    required this.tagline,
    required this.initialCam,
    required this.landmarks,
  });
}

/// 編譯參數注入的 API Key（若設定 --dart-define=GOOGLE_MAPS_API_KEY=... 則優先使用）
const String _envGoogleMapsApiKey = String.fromEnvironment(
  'GOOGLE_MAPS_API_KEY',
  defaultValue: '',
);

/// 預設內建 API Key 的 XOR + Base64 編碼字串（避免明文直接暴露於原始碼）
const String _obfuscatedApiKey =
    'JyQbEWdUNRsnGGMsMgNHfEJifhcoUTx9YTc3L0pnHVQ6dQt+WlJe';
const String _obfuscationMask = 'fmap4-tour-key-2026';

/// 還原經 XOR + Base64 編碼的預設 API Key
String _decodeObfuscatedApiKey() {
  if (_obfuscatedApiKey.isEmpty) return '';
  try {
    final encrypted = base64Decode(_obfuscatedApiKey);
    final mask = utf8.encode(_obfuscationMask);
    final decoded = List<int>.generate(
      encrypted.length,
      (i) => encrypted[i] ^ mask[i % mask.length],
    );
    return utf8.decode(decoded);
  } catch (_) {
    return '';
  }
}

/// 預設 API Key（優先讀取編譯參數，否則還原內建編碼金鑰，亦可於介面自行覆蓋）
String get defaultGoogleMapsApiKey =>
    _envGoogleMapsApiKey.isNotEmpty ? _envGoogleMapsApiKey : _decodeObfuscatedApiKey();

/// 預設起始城市 ID（台中）
const String defaultCityId = 'taichung';

/// 使用 Haversine 半正矢公式計算兩組經緯度間的大圓距離（公里）
double getHaversineDistanceKm(
  double lat1,
  double lng1,
  double lat2,
  double lng2,
) {
  const double earthRadiusKm = 6371.0;
  final double dLat = (lat2 - lat1) * math.pi / 180.0;
  final double dLng = (lng2 - lng1) * math.pi / 180.0;
  final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180.0) *
          math.cos(lat2 * math.pi / 180.0) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusKm * c;
}

/// 依據距離計算最適當的 3D 鏡頭飛行時間（毫秒）
int getFlightDurationMillis(double distanceKm, {double speedMultiplier = 1.0}) {
  double seconds;
  if (distanceKm < 0.1) {
    seconds = 2.0;
  } else if (distanceKm < 0.75) {
    final ratio = (distanceKm - 0.1) / 0.65;
    seconds = 3.5 + ratio.clamp(0.0, 1.0) * 0.5;
  } else if (distanceKm < 2.75) {
    final ratio = (distanceKm - 0.75) / 2.0;
    seconds = 5.0 + ratio.clamp(0.0, 1.0) * 1.5;
  } else {
    final ratio = (distanceKm - 2.75) / 2.25;
    seconds = (7.0 + ratio.clamp(0.0, 1.0) * 3.0).clamp(7.0, 10.5);
  }
  return ((seconds / speedMultiplier) * 1000).round();
}
