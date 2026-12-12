import 'package:material_ui/material_ui.dart';

/// Google Maps API Key 設定對話框
class ApiKeyDialog extends StatefulWidget {
  final String currentKey;
  final bool isCustomKey;
  final bool authFailed;
  final ValueChanged<String> onSave;
  final VoidCallback onReset;

  const ApiKeyDialog({
    super.key,
    required this.currentKey,
    required this.isCustomKey,
    required this.authFailed,
    required this.onSave,
    required this.onReset,
  });

  @override
  State<ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<ApiKeyDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.isCustomKey ? widget.currentKey : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 遮罩顯示金鑰中段字元以保護隱私
  String _maskKey(String key) {
    if (key.isEmpty) return '未設定';
    if (key.length <= 16) return key;
    return '${key.substring(0, 8)}...${key.substring(key.length - 6)}';
  }

  @override
  Widget build(BuildContext context) {
    final String statusText = widget.authFailed
        ? '金鑰驗證失敗'
        : widget.currentKey.isNotEmpty
            ? (widget.isCustomKey ? '自訂金鑰（啟用中）' : '預設金鑰（啟用中）')
            : '尚未設定金鑰';

    final Color statusColor = widget.authFailed
        ? Colors.redAccent
        : widget.currentKey.isNotEmpty
            ? Colors.teal
            : Colors.grey;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.blue.shade600,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.key_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Google Maps API Key 設定',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  '用於載入 3D 實景地圖與地點搜尋',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 目前使用中的金鑰狀態卡片
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '目前使用中的金鑰',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          statusText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _maskKey(widget.currentKey),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '輸入自訂 API Key（留空則恢復預設）',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                hintText: 'AIzaSy...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.isCustomKey)
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              widget.onReset();
            },
            child: const Text('恢復預設金鑰'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            widget.onSave(_controller.text.trim());
          },
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('儲存並重新載入'),
        ),
      ],
    );
  }
}
