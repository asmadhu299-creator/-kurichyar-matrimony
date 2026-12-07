import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

export 'app_loading_view.dart';

/// Alias to easily use this widget as a view inside any page during loading
typedef MatrimonyLoadingView = MatrimonyLoadingScreen;

class MatrimonyLoadingScreen extends StatefulWidget {
  final String statusText;
  final bool hasScaffold;
  final bool isCompact;

  const MatrimonyLoadingScreen({
    super.key,
    this.statusText = 'അനുയോജ്യമായ പൊരുത്തങ്ങൾ കണ്ടെത്തുന്നു...',
    this.hasScaffold = true,
    this.isCompact = false,
  });

  /// Displays the loading screen as a non-dismissible modal dialog
  static Future<T?> show<T>(
    BuildContext context, {
    String statusText = 'ഡാറ്റ ശേഖരിക്കുന്നു...',
    bool isCompact = false,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: false,
      useSafeArea: !isCompact,
      builder: (ctx) => PopScope(
        canPop: false,
        child: MatrimonyLoadingScreen(
          statusText: statusText,
          hasScaffold: !isCompact,
          isCompact: isCompact,
        ),
      ),
    );
  }

  /// Safely dismisses the loading dialog if it is active
  static void hide(BuildContext context) {
    if (context.mounted && Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  @override
  State<MatrimonyLoadingScreen> createState() => _MatrimonyLoadingScreenState();
}

class _MatrimonyLoadingScreenState extends State<MatrimonyLoadingScreen>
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

    // വ്യക്തമായി വശങ്ങളിൽ നിന്ന് അടുത്തേക്ക് വരുന്ന രീതി (Side to side motion)
    _leftHeartSlide = Tween<double>(begin: -52.0, end: -12.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _rightHeartSlide = Tween<double>(begin: 52.0, end: 12.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    // കൂട്ടിമുട്ടുമ്പോൾ മിന്നുന്ന ലൈറ്റ് ആനിമേഷൻ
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

  Widget _buildHeartsAnimation() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return SizedBox(
          width: 170,
          height: 120,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // തിളങ്ങുന്ന സ്വർണ്ണ വലയം
              Container(
                width: 95,
                height: 95,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.amber.shade400, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.withValues(alpha: 0.25),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ],
                ),
              ),

              // കൂട്ടിമുട്ടുമ്പോൾ മിന്നുന്ന സ്വർണ്ണ വെളിച്ചം (Flash Glow)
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
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isCompact) {
      return Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 290),
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeartsAnimation(),
                const SizedBox(height: 14),
                Text(
                  widget.statusText,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.notoSansMalayalam(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F3070),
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
                const SizedBox(height: 6),
                Text(
                  'ദയവായി കാത്തിരിക്കൂ...',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.notoSansMalayalam(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.amber.shade900,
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
          ),
        ),
      );
    }

    final Widget content = PopScope(
      canPop: false,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFFFDF9), // ഇളം ക്രീം
              Color(0xFFFDF7EB),
              Color(0xFFF9EED4),
            ],
          ),
        ),
        child: Stack(
          children: [
            // 1. മുകളിൽ ഇടത് മൂല (Top Left) - ചതുര പാടുകൾ വരാത്ത വെക്റ്റർ ഡിസൈൻ
            Positioned(
              top: 16,
              left: 16,
              child: Icon(
                Icons.spa_rounded,
                size: 34,
                color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
              ),
            ),

            // 2. മുകളിൽ വലത് മൂല (Top Right)
            Positioned(
              top: 16,
              right: 16,
              child: Icon(
                Icons.spa_rounded,
                size: 34,
                color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
              ),
            ),

            // 3. താഴെ ഇടത് മൂല (Bottom Left)
            Positioned(
              bottom: 16,
              left: 16,
              child: Icon(
                Icons.spa_rounded,
                size: 34,
                color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
              ),
            ),

            // 4. താഴെ വലത് മൂല (Bottom Right)
            Positioned(
              bottom: 16,
              right: 16,
              child: Icon(
                Icons.spa_rounded,
                size: 34,
                color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
              ),
            ),

            // 5. കേന്ദ്രത്തിലെ ഹാർട്ട് ആനിമേഷനും എഴുത്തുകളും
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeartsAnimation(),
                  const SizedBox(height: 24),

                  // നക്ഷത്ര ചിഹ്നങ്ങൾ
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.star_border, size: 10, color: Colors.amber.shade700),
                      const SizedBox(width: 8),
                      Icon(Icons.spa, size: 12, color: Colors.amber.shade700),
                      const SizedBox(width: 8),
                      Icon(Icons.star_border, size: 10, color: Colors.amber.shade700),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // പ്രധാന വിവരണം
                  Text(
                    widget.statusText,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.notoSansMalayalam(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0F3070),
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

                  // കാത്തിരിക്കാനുള്ള സന്ദേശം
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
            ),
          ],
        ),
      ),
    );

    if (!widget.hasScaffold) {
      return content;
    }

    return Scaffold(
      body: content,
    );
  }
}
