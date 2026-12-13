import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

/// 啟動時顯示的 3.5 秒動態縮放漸層開場畫面，待結束後自然淡出呈現地圖
class IntroSplashOverlay extends StatefulWidget {
  final VoidCallback onFinished;

  const IntroSplashOverlay({
    super.key,
    required this.onFinished,
  });

  @override
  State<IntroSplashOverlay> createState() => _IntroSplashOverlayState();
}

class _IntroSplashOverlayState extends State<IntroSplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _textOpacity;
  late final Animation<double> _overlayOpacity;
  late final Animation<double> _overlayScale;

  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
    );

    // 0.0 ~ 0.52：Logo 由小到大彈性展開
    _logoScale = Tween<double>(begin: 0.22, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.52, curve: Curves.easeOutBack),
      ),
    );

    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOut),
      ),
    );

    // 0.22 ~ 0.55：標題文字漸層浮現
    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.22, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    // 0.74 ~ 1.0：整體漸層淡出並微幅放大，自然銜接 3D 地圖
    _overlayOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.74, 1.0, curve: Curves.easeInOut),
      ),
    );

    _overlayScale = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.74, 1.0, curve: Curves.easeInOut),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_completed) {
        _completed = true;
        widget.onFinished();
      }
    });

    _controller.forward();
  }

  void _skipIntro() {
    if (_completed) return;
    _completed = true;
    _controller.stop();
    widget.onFinished();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: PointerInterceptor(
        child: GestureDetector(
          onTap: _skipIntro,
          behavior: HitTestBehavior.opaque,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Opacity(
                opacity: _overlayOpacity.value.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: _overlayScale.value,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0.0, -0.1),
                        radius: 1.15,
                        colors: [
                          Color(0xFF164E63),
                          Color(0xFF0F172A),
                          Color(0xFF020617),
                        ],
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Opacity(
                            opacity: _logoOpacity.value.clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: _logoScale.value,
                              child: Container(
                                width: 132,
                                height: 132,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(32),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF0EA5E9)
                                          .withValues(alpha: 0.42),
                                      blurRadius: 36,
                                      spreadRadius: 4,
                                    ),
                                    BoxShadow(
                                      color: const Color(0xFF10B981)
                                          .withValues(alpha: 0.24),
                                      blurRadius: 56,
                                      spreadRadius: 8,
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(32),
                                  child: Image.asset(
                                    'assets/images/fmap4_logo.png',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Opacity(
                            opacity: _textOpacity.value.clamp(0.0, 1.0),
                            child: Column(
                              children: [
                                ShaderMask(
                                  shaderCallback: (bounds) =>
                                      const LinearGradient(
                                    colors: [
                                      Color(0xFF38BDF8),
                                      Color(0xFF34D399),
                                    ],
                                  ).createShader(bounds),
                                  child: const Text(
                                    'fmap4',
                                    style: TextStyle(
                                      fontSize: 34,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.6,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  '城市沉浸式 3D 導覽',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 2.0,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '台中市 3D 衛星實景 · 全球 14 座城市',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.white.withValues(alpha: 0.72),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
