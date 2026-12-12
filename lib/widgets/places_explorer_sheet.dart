import 'package:material_ui/material_ui.dart';
import '../models/landmark.dart';

/// 景點探索器（Places Explorer）底部彈出面板：
/// 提供「收藏景點」與「當前城市景點」分頁切換，並可一鍵啟動各種導覽模式。
class PlacesExplorerSheet extends StatefulWidget {
  final CityConfig selectedCity;
  final List<Landmark> cityLandmarks;
  final List<Landmark> preferredPlaces;
  final bool isDark;
  final int initialTab; // 0 = 收藏, 1 = 城市景點
  final ValueChanged<Landmark> onSelectLandmark;
  final ValueChanged<Landmark> onRemovePreferred;
  final VoidCallback onClearPreferred;
  final VoidCallback onStartPreferredTour;
  final VoidCallback onStartCombinedTour;
  final VoidCallback onStartCityTour;

  const PlacesExplorerSheet({
    super.key,
    required this.selectedCity,
    required this.cityLandmarks,
    required this.preferredPlaces,
    required this.isDark,
    this.initialTab = 1,
    required this.onSelectLandmark,
    required this.onRemovePreferred,
    required this.onClearPreferred,
    required this.onStartPreferredTour,
    required this.onStartCombinedTour,
    required this.onStartCityTour,
  });

  @override
  State<PlacesExplorerSheet> createState() => _PlacesExplorerSheetState();
}

class _PlacesExplorerSheetState extends State<PlacesExplorerSheet> {
  late int _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isDark ? const Color(0xFF181A1D) : Colors.white;
    final textColor = widget.isDark ? Colors.white : const Color(0xFF0F172A);
    final subTextColor = widget.isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final cardBg = widget.isDark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.grey.shade50;
    final borderColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.grey.shade200;

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          // 頂部標題列
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.cyan.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.bookmarks_rounded, color: Colors.cyan, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '景點探索器',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      Text(
                        '點擊任一景點即可將 3D 鏡頭飛往該位置',
                        style: TextStyle(fontSize: 11, color: subTextColor),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: subTextColor),
                  tooltip: '關閉',
                ),
              ],
            ),
          ),

          // 分頁切換列（收藏景點 / 城市景點）
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: widget.isDark ? Colors.black26 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _buildTabButton(
                  index: 0,
                  label: '⭐ 收藏景點 (${widget.preferredPlaces.length})',
                  textColor: textColor,
                  subTextColor: subTextColor,
                ),
                _buildTabButton(
                  index: 1,
                  label: '📍 ${widget.selectedCity.name} 景點 (${widget.cityLandmarks.length})',
                  textColor: textColor,
                  subTextColor: subTextColor,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 內容清單區
          Expanded(
            child: _activeTab == 0
                ? _buildPreferredTab(textColor, subTextColor, cardBg, borderColor)
                : _buildCityLandmarksTab(textColor, subTextColor, cardBg, borderColor),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton({
    required int index,
    required String label,
    required Color textColor,
    required Color subTextColor,
  }) {
    final isSelected = _activeTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (widget.isDark ? Colors.cyan.shade700 : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected
                  ? (widget.isDark ? Colors.white : Colors.black87)
                  : subTextColor,
            ),
          ),
        ),
      ),
    );
  }

  /// 收藏景點分頁
  Widget _buildPreferredTab(
    Color textColor,
    Color subTextColor,
    Color cardBg,
    Color borderColor,
  ) {
    if (widget.preferredPlaces.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bookmark_border_rounded, size: 48, color: subTextColor),
              const SizedBox(height: 12),
              Text(
                '尚未收藏任何景點',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '您可以在景點詳情卡片點擊收藏按鈕，或是透過上方搜尋欄飛往任意地點並加入行程。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: subTextColor),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => setState(() => _activeTab = 1),
                icon: const Icon(Icons.explore_rounded, size: 16),
                label: Text('瀏覽${widget.selectedCity.name}景點'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        // 導覽快速啟動列
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.teal.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.teal.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '⭐ 自訂導覽行程（共 ${widget.preferredPlaces.length} 站）',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.onClearPreferred,
                    icon: const Icon(Icons.delete_outline_rounded, size: 14),
                    label: const Text('全部清除', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onStartPreferredTour();
                    },
                    style: FilledButton.styleFrom(backgroundColor: Colors.teal),
                    icon: const Icon(Icons.play_arrow_rounded, size: 16),
                    label: Text('導覽收藏 (${widget.preferredPlaces.length})'),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onStartCombinedTour();
                    },
                    style: FilledButton.styleFrom(backgroundColor: Colors.indigo),
                    icon: const Icon(Icons.public_rounded, size: 16),
                    label: Text(
                      '導覽全部 (${widget.cityLandmarks.length + widget.preferredPlaces.length})',
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onStartCityTour();
                    },
                    child: Text('🏛️ 城市 (${widget.cityLandmarks.length})'),
                  ),
                ],
              ),
            ],
          ),
        ),
        ...widget.preferredPlaces.asMap().entries.map((entry) {
          final idx = entry.key;
          final lm = entry.value;
          return _buildLandmarkTile(
            index: idx,
            landmark: lm,
            textColor: textColor,
            subTextColor: subTextColor,
            cardBg: cardBg,
            borderColor: borderColor,
            trailingAction: IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
              tooltip: '從收藏移除',
              onPressed: () => widget.onRemovePreferred(lm),
            ),
          );
        }),
      ],
    );
  }

  /// 城市景點分頁
  Widget _buildCityLandmarksTab(
    Color textColor,
    Color subTextColor,
    Color cardBg,
    Color borderColor,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: widget.cityLandmarks.length,
      itemBuilder: (context, idx) {
        final lm = widget.cityLandmarks[idx];
        return _buildLandmarkTile(
          index: idx,
          landmark: lm,
          textColor: textColor,
          subTextColor: subTextColor,
          cardBg: cardBg,
          borderColor: borderColor,
        );
      },
    );
  }

  Widget _buildLandmarkTile({
    required int index,
    required Landmark landmark,
    required Color textColor,
    required Color subTextColor,
    required Color cardBg,
    required Color borderColor,
    Widget? trailingAction,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          Navigator.of(context).pop();
          widget.onSelectLandmark(landmark);
        },
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              // 景點實景縮圖或圖示方塊
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: landmark.image != null
                    ? (landmark.image!.startsWith('http')
                        ? Image.network(
                            landmark.image!,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.cyan.withValues(alpha: 0.25),
                                    Colors.indigo.withValues(alpha: 0.3),
                                  ],
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                landmark.glyph,
                                style: const TextStyle(fontSize: 26),
                              ),
                            ),
                          )
                        : Image.asset(
                            landmark.image!,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                          ))
                    : Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.cyan.withValues(alpha: 0.25),
                              Colors.indigo.withValues(alpha: 0.3),
                            ],
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(landmark.glyph, style: const TextStyle(fontSize: 26)),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '#${index + 1} ',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.cyan,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            landmark.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      landmark.category,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.cyan.shade400,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      landmark.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: subTextColor),
                    ),
                  ],
                ),
              ),
              ?trailingAction,
              const Icon(Icons.near_me_rounded, color: Colors.cyan, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
