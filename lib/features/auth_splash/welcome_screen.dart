import 'dart:async';
import 'package:flutter/material.dart';

class WelcomeScreen extends StatefulWidget {
  final VoidCallback? onGetStarted;

  const WelcomeScreen({
    super.key,
    this.onGetStarted,
  });

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  // കാണിക്കേണ്ട വരികൾ (Content List)
  final List<Map<String, String>> _welcomeMessages = [
    {
      'title': 'ഹൃദ്യമായ സ്വാഗതം',
      'subtitle': 'നന്മ നിറഞ്ഞ ഒരു പുതിയ തുടക്കത്തിലേക്ക്...',
    },
    {
      'title': 'പാരമ്പര്യത്തിന്റെ കരുത്ത്',
      'subtitle': 'കുടുംബവേരുകൾ തൊട്ടറിഞ്ഞ്, സംസ്കാരം കാത്തുസൂക്ഷിച്ച്...',
    },
    {
      'title': 'മനസ്സുകൾ ഒന്നാകട്ടെ',
      'subtitle': 'ഹൃദയങ്ങൾ തമ്മിലിണങ്ങുന്ന പൊരുത്തം, ജീവിതകാലം മുഴുവൻ...',
    },
    {
      'title': 'കുടുംബമാല',
      'subtitle': 'ബന്ധങ്ങൾ പരസ്പരം കോർത്തെടുക്കുന്ന സ്നേഹക്കൂട്ട്.',
    },
  ];

  int _currentIndex = 0;
  bool _isVisible = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTextAnimationLoop();
  }

  void _startTextAnimationLoop() {
    // ഓരോ 4 സെക്കൻഡിലും എഴുത്ത് മാഞ്ഞ് അടുത്തത് വരുന്നു
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!mounted) return;

      // 1. എഴുത്ത് മാഞ്ഞുപോകുന്നു (Fade Out)
      setState(() {
        _isVisible = false;
      });

      // 2. പകുതി സെക്കൻഡിന് ശേഷം അടുത്ത എഴുത്ത് തെളിയുന്നു (Fade In)
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        setState(() {
          _currentIndex = (_currentIndex + 1) % _welcomeMessages.length;
          _isVisible = true;
        });
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentMsg = _welcomeMessages[_currentIndex];

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. പശ്ചാത്തല ഫോട്ടോ (assets/welcome_bg.jpg)
          Image.asset(
            'assets/welcome_bg.jpg',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return Image.asset(
                'assets/images/welcome_bg.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: const Color(0xFF000080),
                    child: const Center(
                      child: Icon(Icons.image_not_supported, color: Colors.white54, size: 40),
                    ),
                  );
                },
              );
            },
          ),

          // 2. എഴുത്ത് വ്യക്തമായി വായിക്കാൻ വേണ്ടിയുള്ള ഇരുണ്ട ഷേഡ് (Overlay Gradient)
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.3),
                  Colors.black.withValues(alpha: 0.75),
                ],
              ),
            ),
          ),

          // 3. തെളിഞ്ഞുവരികയും മാഞ്ഞുപോവുകയും ചെയ്യുന്ന എഴുത്ത് (AnimatedOpacity)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: AnimatedOpacity(
                opacity: _isVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 800), // മാറുന്ന വേഗത
                curve: Curves.easeInOut,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // പ്രധാന തലക്കെട്ട്
                    Text(
                      currentMsg['title'] ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.8,
                        shadows: [
                          Shadow(
                            blurRadius: 10,
                            color: Colors.black,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // വിവരണ വരികൾ
                    Text(
                      currentMsg['subtitle'] ?? '',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white.withValues(alpha: 0.9),
                        height: 1.5,
                        shadows: const [
                          Shadow(
                            blurRadius: 8,
                            color: Colors.black,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. താഴെ മുന്നോട്ട് പോകാനുള്ള ബട്ടൺ
          Positioned(
            bottom: 24,
            left: 24,
            right: 24,
            child: SafeArea(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 4,
                ),
                onPressed: () {
                  if (widget.onGetStarted != null) {
                    widget.onGetStarted!();
                  } else if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    Navigator.pushReplacementNamed(context, '/login');
                  }
                },
                child: const Text(
                  'തുടങ്ങാം (Get Started)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
