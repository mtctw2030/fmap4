// 非網頁平台的語音唸讀空實作：回傳 false 表示目前平台還不能唸，
// 畫面會跳提示請改用網頁版（Chrome）試聽
bool speakYuyuan(String text) => false;

// 停止唸讀（空實作，網頁版才真的有聲音要停）
void stopYuyuanSpeech() {}
