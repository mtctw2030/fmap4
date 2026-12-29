import 'dart:convert';
import 'dart:typed_data';

// Material 與基礎元件（Text、Border、TextStyle 等）都由 material_ui 提供；
// 若出現找不到名稱，先跑 flutter pub get 更新套件
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/landmark.dart';
import '../services/yuyuan_speech.dart';
import 'yuyuan_avatar_data.dart';

// 芋圓頭像圖片位元組（只解碼一次，之後重複使用）
// 冬裝：綠色針織毛衣＋背心圍巾；聖誕裝：聖誕帽＋紅白圍巾
final Uint8List _yuyuanWinterBytes = base64Decode(yuyuanAvatarBase64);
final Uint8List _yuyuanChristmasBytes = base64Decode(
  yuyuanChristmasAvatarBase64,
);

// 記住換角色選擇用的儲存鍵（SharedPreferences）
const String _outfitPrefsKey = 'yuyuan_helper_outfit';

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

  // 目前造型：false＝冬裝、true＝聖誕裝（選擇會記住，下次開啟沿用）
  bool _isChristmas = false;

  // 是否正在唸說明（按鈕在「唸給我聽／停止唸讀」之間切換）
  bool _isSpeaking = false;

  @override
  void initState() {
    super.initState();
    // 一進來先讀上次選的造型
    _loadOutfit();
  }

  @override
  void dispose() {
    // 離開畫面時停掉語音，避免聲音留著唸
    stopYuyuanSpeech();
    super.dispose();
  }

  // 讀取記住的造型選擇（沒有紀錄就用冬裝）
  Future<void> _loadOutfit() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isChristmas = prefs.getString(_outfitPrefsKey) == 'christmas';
    });
  }

  // 換造型並記住選擇
  Future<void> _changeOutfit(bool isChristmas) async {
    setState(() => _isChristmas = isChristmas);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _outfitPrefsKey,
      isChristmas ? 'christmas' : 'winter',
    );
  }

  // 目前要顯示的芋圓圖片
  Uint8List get _avatarBytes =>
      _isChristmas ? _yuyuanChristmasBytes : _yuyuanWinterBytes;

  // 操作說明文字（畫面顯示與語音唸讀共用同一份）
  String get _guideText =>
      '這裡是${widget.cityName}的 3D 實景地圖，拖曳可以移動、'
      '滾輪或雙指可以縮放、按住右鍵拖曳（手機雙指旋轉）可以轉角度看建築物。';

  // 按「唸給我聽」：網頁版用瀏覽器語音唸說明；再按一次停止
  void _toggleSpeak() {
    if (_isSpeaking) {
      stopYuyuanSpeech();
      setState(() => _isSpeaking = false);
      return;
    }
    final started = speakYuyuan('芋圓小幫手。$_guideText');
    if (started) {
      setState(() => _isSpeaking = true);
    } else {
      // 非網頁平台還不能唸，跳提示說明
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('語音唸讀請用網頁版（Chrome）試聽喔！')));
    }
  }

  // 收合泡泡時順便停掉語音
  void _closeBubble() {
    if (_isSpeaking) {
      stopYuyuanSpeech();
      _isSpeaking = false;
    }
    setState(() => _isOpen = false);
  }

  // 造型切換小按鈕：選中的那個填色，未選的只有邊框
  Widget _outfitChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? Colors.cyan.withValues(alpha: 0.85)
              : Colors.cyan.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.cyan.withValues(alpha: 0.45)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : Colors.cyan,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final panelBg = widget.isDarkTheme
        ? const Color(0xFF1A1C1E).withValues(alpha: 0.95)
        : Colors.white.withValues(alpha: 0.97);
    final panelText = widget.isDarkTheme
        ? Colors.white
        : const Color(0xFF1E293B);
    final panelSubText = widget.isDarkTheme
        ? Colors.grey.shade400
        : Colors.grey.shade600;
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
                        onTap: _closeBubble,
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
                    _guideText,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: panelSubText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // 語音唸讀按鈕：唸給我聽／停止唸讀
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _toggleSpeak,
                      icon: Icon(
                        _isSpeaking
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_rounded,
                        size: 15,
                      ),
                      label: Text(_isSpeaking ? '停止唸讀' : '唸給我聽'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        textStyle: const TextStyle(fontSize: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // 換角色：冬裝／聖誕裝切換，選擇會記住
                  Row(
                    children: [
                      Text(
                        '換角色：',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: panelText,
                        ),
                      ),
                      const SizedBox(width: 6),
                      // 冬裝按鈕
                      _outfitChip(
                        label: '❄️ 冬裝',
                        selected: !_isChristmas,
                        onTap: () => _changeOutfit(false),
                      ),
                      const SizedBox(width: 6),
                      // 聖誕裝按鈕
                      _outfitChip(
                        label: '🎄 聖誕裝',
                        selected: _isChristmas,
                        onTap: () => _changeOutfit(true),
                      ),
                    ],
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
                          _closeBubble();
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
                            _closeBubble();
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
                            _closeBubble();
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

          // 芋圓本體（依選擇顯示冬裝／聖誕裝，點她開關泡泡）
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
                        _avatarBytes,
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
