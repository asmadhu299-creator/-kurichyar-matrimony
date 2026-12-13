import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// An elegant matrimonial loading view supporting both full-screen loading
/// and global popup dialog loading (`AppLoadingView.show` / `AppLoadingView.hide`).
class AppLoadingView extends StatefulWidget {
  final String statusText;
  final bool isOverlay;

  const AppLoadingView({
    super.key,
    this.statusText = 'വിവരങ്ങൾ ശേഖരിക്കുന്നു...',
    this.isOverlay = false,
  });

  /// 1. ഡയലോഗ് ആയി സ്ക്രീനിന്റെ മുകളിൽ കാണിക്കാൻ (Global Dialog Loader)
  static void show(
    BuildContext context, {
    String statusText = 'വിവരങ്ങൾ ശേഖരിക്കുന്നു...',
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      useSafeArea: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AppLoadingView(statusText: statusText, isOverlay: true),
      ),
    );
  }

  /// 2. ലോഡിംഗ് പൂർത്തിയാകുമ്പോൾ മാറ്റാൻ
  static void hide(BuildContext context) {
    if (context.mounted && Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  @override
  State<AppLoadingView> createState() => _AppLoadingViewState();
}

class _AppLoadingViewState extends State<AppLoadingView>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _leftHeartSlide;
  late Animation<double> _rightHeartSlide;
  late Animation<double> _glowOpacity;
  late Animation<double> _glowScale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _leftHeartSlide = Tween<double>(begin: -45.0, end: -12.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic),
    );

    _rightHeartSlide = Tween<double>(begin: 45.0, end: 12.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic),
    );

    _glowOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.65, 1.0, curve: Curves.easeIn),
      ),
    );

    _glowScale = Tween<double>(begin: 0.5, end: 1.3).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.65, 1.0, curve: Curves.easeOutBack),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return SizedBox(
                width: 150,
                height: 110,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // കൂട്ടിമുട്ടുമ്പോൾ വിരിയുന്ന ലൈറ്റ് ഗ്ലോ
                    Transform.scale(
                      scale: _glowScale.value,
                      child: Opacity(
                        opacity: _glowOpacity.value,
                        child: Container(
                          width: 85,
                          height: 85,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                Colors.amber.shade200.withValues(alpha: 0.9),
                                Colors.amber.shade400.withValues(alpha: 0.4),
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            color: Colors.amber,
                            size: 32,
                          ),
                        ),
                      ),
                    ),

                    // ഇടത്തുനിന്ന് വരുന്ന പിങ്ക് ഹാർട്ട്
                    Transform.translate(
                      offset: Offset(_leftHeartSlide.value, 0),
                      child: const Icon(
                        Icons.favorite,
                        color: Color(0xFFE94D8A),
                        size: 46,
                      ),
                    ),

                    // വലത്തുനിന്ന് വരുന്ന ബ്ലൂ ഹാർട്ട്
                    Transform.translate(
                      offset: Offset(_rightHeartSlide.value, 0),
                      child: const Icon(
                        Icons.favorite,
                        color: Color(0xFF0F3070),
                        size: 46,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          Text(
            widget.statusText,
            textAlign: TextAlign.center,
            style: GoogleFonts.notoSansMalayalam(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0A2558),
              height: 1.4,
            ).copyWith(
              fontFamilyFallback: const [
                'Noto Sans Malayalam',
                'Manjari',
                'Gayathri',
                'Chilanka',
                'Roboto',
                'sans-serif',
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'ദയവായി കാത്തിരിക്കൂ...',
            textAlign: TextAlign.center,
            style: GoogleFonts.notoSansMalayalam(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.brown.shade400,
              height: 1.4,
            ).copyWith(
              fontFamilyFallback: const [
                'Noto Sans Malayalam',
                'Manjari',
                'Gayathri',
                'Chilanka',
                'Roboto',
                'sans-serif',
              ],
            ),
          ),
        ],
      ),
    );

    // ഡയലോഗ് ആയി വരുമ്പോൾ
    if (widget.isOverlay) {
      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFDF8),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.amber.shade200, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 20,
              ),
            ],
          ),
          child: content,
        ),
      );
    }

    // ഫുൾ സ്ക്രീൻ പേജ് ആയി വരുമ്പോൾ
    return Scaffold(
      backgroundColor: const Color(0xFFFBF6EB),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/wedding_loading_bg.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Image.asset(
              'assets/images/wedding_loading_bg.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: const Color(0xFFFBF6EB),
              ),
            ),
          ),
          content,
        ],
      ),
    );
  }
}
