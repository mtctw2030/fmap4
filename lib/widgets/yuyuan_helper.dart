import 'dart:convert';
import 'dart:typed_data';

// Material 與基礎元件（Text、Border、TextStyle 等）都由 material_ui 提供；
// 若出現找不到名稱，先跑 flutter pub get 更新套件
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import '../models/landmark.dart';
import 'yuyuan_avatar_data.dart';

// 芋圓頭像圖片位元組（只解碼一次，之後重複使用）
final Uint8List _yuyuanAvatarBytes = base64Decode(yuyuanAvatarBase64);

/// 芋圓小幫手：站在地圖角落，點她跳出說明泡泡與常用地點按鈕
class YuyuanHelper extends StatefulWidget {
  /// 目前城市名稱（泡泡裡顯示）
  final String cityName;

  /// 常用地點清單（目前城市的景點，取前幾個顯示）
  final List<Landmark> landmarks;

  /// 是否深色主題（泡泡配色跟著主畫面）
  final bool isDarkTheme;

  /// 點常用地點時飛往該景點
  final void Function(Landmark landmark) onSelectLandmark;

  /// 回到城市總覽視角
  final VoidCallback onOverview;

  /// 開始自動巡迴導覽
  final VoidCallback onStartTour;

  const YuyuanHelper({
    super.key,
    required this.cityName,
    required this.landmarks,
    required this.isDarkTheme,
    required this.onSelectLandmark,
    required this.onOverview,
    required this.onStartTour,
  });

  @override
  State<YuyuanHelper> createState() => _YuyuanHelperState();
}

class _YuyuanHelperState extends State<YuyuanHelper> {
  // 說明泡泡是否展開
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final panelBg = widget.isDarkTheme
        ? const Color(0xFF1A1C1E).withValues(alpha: 0.95)
        : Colors.white.withValues(alpha: 0.97);
    final panelText =
        widget.isDarkTheme ? Colors.white : const Color(0xFF1E293B);
    final panelSubText =
        widget.isDarkTheme ? Colors.grey.shade400 : Colors.grey.shade600;
    final panelBorder = widget.isDarkTheme
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.grey.shade300;

    // PointerInterceptor 讓網頁版點按不會穿透到地圖 iframe
    return PointerInterceptor(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 說明泡泡（點芋圓展開／收合）
          if (_isOpen) ...[
            Container(
              width: 272,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: panelBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: panelBorder),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black45,
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 泡泡標題
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '芋圓小幫手',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: panelText,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _isOpen = false),
                        borderRadius: BorderRadius.circular(8),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: panelSubText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // 3D 地圖操作說明
                  Text(
                    '這裡是${widget.cityName}的 3D 實景地圖，拖曳可以移動、'
                    '滾輪或雙指可以縮放、按住右鍵拖曳（手機雙指旋轉）可以轉角度看建築物。',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: panelSubText,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '常用地點，點了直接飛過去：',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: panelText,
                    ),
                  ),
                  const SizedBox(height: 6),
                  // 常用地點按鈕（目前城市前 6 個景點）
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: widget.landmarks.take(6).map((lm) {
                      return InkWell(
                        onTap: () {
                          setState(() => _isOpen = false);
                          widget.onSelectLandmark(lm);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.cyan.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.cyan.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            '${lm.glyph} ${lm.name}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.cyan,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  // 快捷動作：回總覽／自動導覽
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(() => _isOpen = false);
                            widget.onOverview();
                          },
                          icon: const Icon(Icons.public_rounded, size: 15),
                          label: const Text('回總覽'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            textStyle: const TextStyle(fontSize: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            setState(() => _isOpen = false);
                            widget.onStartTour();
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 15),
                          label: const Text('自動導覽'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.cyan.shade600,
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            textStyle: const TextStyle(fontSize: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          // 芋圓本體（冬裝造型，點她開關泡泡）
          Tooltip(
            message: '芋圓小幫手',
            child: InkWell(
              onTap: () => setState(() => _isOpen = !_isOpen),
              borderRadius: BorderRadius.circular(36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: panelBg,
                      border: Border.all(color: panelBorder, width: 1.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black45,
                          blurRadius: 14,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.memory(
                        _yuyuanAvatarBytes,
                        fit: BoxFit.cover,
                        // 圖片載入失敗時退回芋圓表情，不讓畫面破圖
                        errorBuilder: (_, _, _) => const Center(
                          child: Text('🍠', style: TextStyle(fontSize: 30)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: panelBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: panelBorder),
                    ),
                    child: Text(
                      '芋圓小幫手',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: panelText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
