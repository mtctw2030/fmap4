import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../models/landmark.dart';

/// 地點自動完成搜尋建議項目
class PlaceSuggestion {
  final String placeId;
  final String mainText;
  final String secondaryText;

  const PlaceSuggestion({
    required this.placeId,
    required this.mainText,
    required this.secondaryText,
  });
}

/// Google Places API (New) 搜尋服務：提供全球地點自動完成、座標解析與景點照片取得
class PlacesService {
  static final Map<String, String> _photoUrlCache = {};
  static const String _mobileReferer = 'https://mtctw2030.github.io/fmap4/';

  /// 組合請求標頭（非 Web 平台補上 Referer，以符合 API Key 的網站限制）
  static Map<String, String> _headers(Map<String, String> extra) {
    return {
      if (!kIsWeb) 'Referer': _mobileReferer,
      ...extra,
    };
  }

  /// 依照片資源名稱取得可直接顯示的 Google Maps 照片網址
  static Future<String?> _resolvePhotoUri({
    required String photoName,
    required String apiKey,
    int maxWidthPx = 800,
  }) async {
    if (photoName.isEmpty || apiKey.trim().isEmpty) return null;
    final uri = Uri.parse(
      'https://places.googleapis.com/v1/$photoName/media'
      '?maxWidthPx=$maxWidthPx&skipHttpRedirect=true&key=${apiKey.trim()}',
    );
    try {
      final res = await http.get(uri, headers: _headers({}));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return data['photoUri']?.toString();
    } catch (_) {
      return null;
    }
  }

  /// 透過 Google Places Text Search 取得景點的 Google Maps 實景照片網址（附記憶體快取）
  static Future<String?> fetchLandmarkPhotoUrl({
    required Landmark landmark,
    required String apiKey,
  }) async {
    final cached = _photoUrlCache[landmark.id];
    if (cached != null) return cached;
    if (apiKey.trim().isEmpty) return null;

    final uri = Uri.parse('https://places.googleapis.com/v1/places:searchText');
    final body = {
      'textQuery': landmark.name,
      'languageCode': 'zh-TW',
      'locationBias': {
        'circle': {
          'center': {'latitude': landmark.lat, 'longitude': landmark.lng},
          'radius': 5000.0,
        },
      },
    };

    try {
      final res = await http.post(
        uri,
        headers: _headers({
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': apiKey.trim(),
          'X-Goog-FieldMask': 'places.photos',
        }),
        body: jsonEncode(body),
      );
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final places = data['places'] as List<dynamic>? ?? [];
      if (places.isEmpty) return null;
      final photos = places.first['photos'] as List<dynamic>? ?? [];
      if (photos.isEmpty) return null;
      final photoName = photos.first['name']?.toString() ?? '';
      final photoUri = await _resolvePhotoUri(
        photoName: photoName,
        apiKey: apiKey,
      );
      if (photoUri != null && photoUri.isNotEmpty) {
        _photoUrlCache[landmark.id] = photoUri;
      }
      return photoUri;
    } catch (_) {
      return null;
    }
  }
  /// 依關鍵字與目前城市中心座標搜尋地點建議（使用繁體中文 zh-TW）
  static Future<List<PlaceSuggestion>> autocomplete({
    required String query,
    required String apiKey,
    double? biasLat,
    double? biasLng,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || apiKey.trim().isEmpty) return [];

    final uri = Uri.parse('https://places.googleapis.com/v1/places:autocomplete');
    final body = <String, dynamic>{
      'input': trimmed,
      'languageCode': 'zh-TW',
    };

    if (biasLat != null && biasLng != null) {
      body['locationBias'] = {
        'circle': {
          'center': {'latitude': biasLat, 'longitude': biasLng},
          'radius': 25000.0,
        },
      };
    }

    try {
      final res = await http.post(
        uri,
        headers: _headers({
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': apiKey.trim(),
        }),
        body: jsonEncode(body),
      );
      if (res.statusCode != 200) return [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final suggestions = data['suggestions'] as List<dynamic>? ?? [];
      return suggestions
          .map((s) => s['placePrediction'])
          .where((p) => p != null)
          .map((p) {
        final structured = p['structuredFormat'] as Map<String, dynamic>? ?? {};
        final main = structured['mainText']?['text']?.toString() ??
            p['text']?['text']?.toString() ??
            '未知地點';
        final secondary = structured['secondaryText']?['text']?.toString() ?? '';
        return PlaceSuggestion(
          placeId: p['placeId']?.toString() ?? '',
          mainText: main,
          secondaryText: secondary,
        );
      }).where((e) => e.placeId.isNotEmpty).toList();
    } catch (_) {
      return [];
    }
  }

  /// 依 placeId 取得地點詳細座標與名稱，並轉換為 3D 地圖用的 Landmark
  static Future<Landmark?> fetchPlaceDetail({
    required String placeId,
    required String apiKey,
  }) async {
    if (placeId.trim().isEmpty || apiKey.trim().isEmpty) return null;
    final cleanId = placeId.replaceFirst('places/', '');
    final uri = Uri.parse(
      'https://places.googleapis.com/v1/places/$cleanId?languageCode=zh-TW',
    );

    try {
      final res = await http.get(
        uri,
        headers: _headers({
          'X-Goog-Api-Key': apiKey.trim(),
          'X-Goog-FieldMask':
              'id,displayName,formattedAddress,location,types,photos',
        }),
      );
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final loc = data['location'] as Map<String, dynamic>?;
      if (loc == null) return null;
      final lat = (loc['latitude'] as num).toDouble();
      final lng = (loc['longitude'] as num).toDouble();
      final name = data['displayName']?['text']?.toString() ?? '搜尋地點';
      final address = data['formattedAddress']?.toString() ?? '';
      String? photoUri;
      final photos = data['photos'] as List<dynamic>? ?? [];
      if (photos.isNotEmpty) {
        final photoName = photos.first['name']?.toString() ?? '';
        photoUri = await _resolvePhotoUri(
          photoName: photoName,
          apiKey: apiKey,
        );
      }

      return Landmark(
        id: 'search-$cleanId',
        name: name,
        placeId: cleanId,
        lat: lat,
        lng: lng,
        altitude: 40,
        camAltitude: 180,
        camRange: 800,
        camTilt: 56,
        camHeading: 0,
        category: '搜尋地點',
        description: address.isNotEmpty ? address : '透過 Google Places 搜尋飛往的地點',
        highlights: [if (address.isNotEmpty) address],
        glyph: '📍',
        image: photoUri,
      );
    } catch (_) {
      return null;
    }
  }
}
