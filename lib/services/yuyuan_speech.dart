// 芋圓小幫手語音唸讀入口：網頁版用瀏覽器內建 speechSynthesis（不用金鑰），
// 非網頁平台先用空實作，之後要接手機語音再補上
export 'yuyuan_speech_stub.dart'
    if (dart.library.js_interop) 'yuyuan_speech_web.dart';
