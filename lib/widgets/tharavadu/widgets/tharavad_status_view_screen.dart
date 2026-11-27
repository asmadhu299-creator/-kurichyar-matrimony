import 'package:flutter/material.dart';

/// തറവാട് സ്റ്റാറ്റസ് ഐക്കൺ (ആനിമേറ്റഡ് റൊട്ടേറ്റിംഗ് ഗ്രേഡിയന്റ് റിംഗ് ഉള്ള വിഡ്ജറ്റ്)
class TharavadStatusItem extends StatefulWidget {
  final String tharavadName;
  final String imageUrl;
  final VoidCallback onTap;
  final VoidCallback? onAddStatus;
  final bool hasUnseenStatus;

  const TharavadStatusItem({
    super.key,
    required this.tharavadName,
    required this.imageUrl,
    required this.onTap,
    this.onAddStatus,
    this.hasUnseenStatus = true,
  });

  @override
  State<TharavadStatusItem> createState() => _TharavadStatusItemState();
}

class _TharavadStatusItemState extends State<TharavadStatusItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    if (widget.hasUnseenStatus) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant TharavadStatusItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hasUnseenStatus != oldWidget.hasUnseenStatus) {
      if (widget.hasUnseenStatus) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: widget.onTap,
            child: Stack(
              children: [
                // ചുറ്റും റൗണ്ടിൽ കളർ ലൈറ്റ് ആനിമേഷൻ ചെയ്യുന്ന ഗ്രേഡിയന്റ് റിംഗ്
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Transform.rotate(
                      angle: widget.hasUnseenStatus
                          ? _controller.value * 2 * 3.1415926535
                          : 0.0,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: widget.hasUnseenStatus
                              ? const SweepGradient(
                                  colors: [
                                    Colors.amber,
                                    Colors.redAccent,
                                    Colors.purpleAccent,
                                    Colors.blueAccent,
                                    Colors.amber,
                                  ],
                                )
                              : const SweepGradient(
                                  colors: [Colors.grey, Colors.black26, Colors.grey],
                                ),
                        ),
                      ),
                    );
                  },
                ),

                // അകത്തെ തറവാട് ഫോട്ടോ / ഐക്കൺ
                Container(
                  margin: const EdgeInsets.all(3),
                  width: 66,
                  height: 66,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(2),
                  child: ClipOval(
                    child: (widget.imageUrl.isNotEmpty)
                        ? Image.network(
                            widget.imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.home, color: Color(0xFF000080), size: 30),
                          )
                        : const Icon(Icons.home, color: Color(0xFF000080), size: 30),
                  ),
                ),

                // താഴെ വലതുവശത്ത് പുതിയ സ്റ്റാറ്റസ് ഇടാനുള്ള (+) ബട്ടൺ
                if (widget.onAddStatus != null)
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: widget.onAddStatus,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF000080),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
                          ],
                        ),
                        child: const Icon(Icons.add, color: Colors.white, size: 14),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 76,
            child: Text(
              widget.tharavadName,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ഫുൾസ്ക്രീൻ സ്റ്റാറ്റസ് വ്യൂവർ (WhatsApp / Instagram Stories മാതൃകയിൽ)
class StatusViewScreen extends StatefulWidget {
  final String tharavadName;
  final List<String> statusImages; // ആ തറവാട്ടിലെ സ്റ്റാറ്റസ് ഫോട്ടോകളുടെ ലിസ്റ്റ്
  final Duration storyDuration;

  const StatusViewScreen({
    super.key,
    required this.tharavadName,
    required this.statusImages,
    this.storyDuration = const Duration(seconds: 5), // ഓരോ സ്റ്റാറ്റസും നിൽക്കുന്ന സമയം
  });

  @override
  State<StatusViewScreen> createState() => _StatusViewScreenState();
}

class _StatusViewScreenState extends State<StatusViewScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // ഒരൊറ്റ AnimationController ആരംഭിച്ച് റീയൂസ് ചെയ്യുന്നു (മെമ്മറി ലീക്കുകൾ ഒഴിവാക്കാൻ)
    _animController = AnimationController(
      vsync: this,
      duration: widget.storyDuration,
    );

    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _onNextStatus();
      }
    });

    if (widget.statusImages.isNotEmpty) {
      _startStatusTimer();
    }
  }

  void _startStatusTimer() {
    _animController.reset();
    _animController.forward();
  }

  void _onNextStatus() {
    if (_currentIndex < widget.statusImages.length - 1) {
      setState(() {
        _currentIndex++;
      });
      _startStatusTimer();
    } else {
      if (mounted) Navigator.pop(context); // അവസാന സ്റ്റാറ്റസ് കഴിഞ്ഞാൽ തിരികെ പോകും
    }
  }

  void _onPreviousStatus() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
      });
      _startStatusTimer();
    } else {
      _startStatusTimer(); // ആദ്യ സ്റ്റാറ്റസ് ആണെങ്കിൽ വീണ്ടും ആദ്യം മുതൽ പ്ലേ ചെയ്യും
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.statusImages.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          title: Text(widget.tharavadName),
        ),
        body: const Center(
          child: Text(
            'സ്റ്റാറ്റസുകൾ ലഭ്യമല്ല',
            style: TextStyle(color: Colors.white70),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        // ടാപ്പ് ചെയ്യുമ്പോൾ അടുത്തതിലേക്ക് അല്ലെങ്കിൽ മുൻപിലേക്ക്
        onTapUp: (details) {
          final screenWidth = MediaQuery.of(context).size.width;
          if (details.globalPosition.dx < screenWidth / 3) {
            _onPreviousStatus();
          } else {
            _onNextStatus();
          }
        },
        // വിരൽ അമർത്തിപ്പിടിച്ചാൽ (Hold to Pause) സ്റ്റാറ്റസ് താൽക്കാലികമായി നിർത്തും
        onLongPressStart: (_) {
          _animController.stop();
        },
        // വിരൽ എടുത്താൽ വീണ്ടും പ്ലേ ചെയ്യും
        onLongPressEnd: (_) {
          _animController.forward();
        },
        child: Stack(
          children: [
            // 1. സ്റ്റാറ്റസ് ഫോട്ടോ / മീഡിയ
            Center(
              child: Image.network(
                widget.statusImages[_currentIndex],
                fit: BoxFit.contain,
                width: double.infinity,
                height: double.infinity,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  );
                },
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Text('സ്റ്റാറ്റസ് ലോഡ് ആയില്ല', style: TextStyle(color: Colors.white)),
                ),
              ),
            ),

            // 2. മുകളിലെ ആനിമേറ്റഡ് പ്രോഗ്രസ്സ് ബാറും തറവാട് വിവരങ്ങളും
            SafeArea(
              child: Column(
                children: [
                  // ലൈവ് പ്രോഗ്രസ്സ് ഇൻഡിക്കേറ്റർ ലൈനുകൾ (AnimatedBuilder വഴി സ്മൂത്തായി ഫിൽ ആകുന്നു)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: AnimatedBuilder(
                      animation: _animController,
                      builder: (context, child) {
                        return Row(
                          children: widget.statusImages.asMap().entries.map((entry) {
                            double value = 0.0;
                            if (entry.key == _currentIndex) {
                              value = _animController.value;
                            } else if (entry.key < _currentIndex) {
                              value = 1.0;
                            } else {
                              value = 0.0;
                            }

                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    value: value,
                                    minHeight: 2.5,
                                    backgroundColor: Colors.white24,
                                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ),

                  // തറവാട് പേരും വിവരങ്ങളും ക്ലോസ് ബട്ടണും
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.account_balance_rounded, color: Color(0xFF000080), size: 22),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.tharavadName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              const Text(
                                'തറവാട് സ്റ്റാറ്റസ് • ലൈവ്',
                                style: TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                          onPressed: () => Navigator.pop(context),
                        ),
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
  }
}
