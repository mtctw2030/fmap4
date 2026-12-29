import 'dart:js_interop';

import 'package:web/web.dart' as web;

// 網頁版語音唸讀：用瀏覽器內建 speechSynthesis，繁體中文唸說明，不用金鑰
// 回傳 true 表示已開始唸；瀏覽器不支援時回傳 false
bool speakYuyuan(String text) {
  try {
    final synth = web.window.speechSynthesis;
    // 先停掉上一段，避免連按時聲音疊在一起
    synth.cancel();

    final utterance = web.SpeechSynthesisUtterance(text);
    // 指定繁體中文（台灣），語速稍慢一點比較好聽清楚
    utterance.lang = 'zh-TW';
    utterance.rate = 0.95;

    // 盡量挑中文語音（優先 zh-TW，其次其他中文），找不到就用瀏覽器預設
    final voices = synth.getVoices().toDart;
    web.SpeechSynthesisVoice? chosen;
    for (final voice in voices) {
      final lang = voice.lang.toLowerCase();
      if (lang == 'zh-tw') {
        chosen = voice;
        break;
      }
      if (chosen == null && lang.startsWith('zh')) {
        chosen = voice;
      }
    }
    if (chosen != null) {
      utterance.voice = chosen;
    }

    synth.speak(utterance);
    return true;
  } catch (_) {
    // 極少數瀏覽器沒有語音功能時，安靜回傳 false 讓畫面提示
    return false;
  }
}

// 停止唸讀：取消目前正在唸與排隊中的語音
void stopYuyuanSpeech() {
  try {
    web.window.speechSynthesis.cancel();
  } catch (_) {
    // 沒有語音功能時不用處理
  }
}
