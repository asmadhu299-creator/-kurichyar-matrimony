import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/first_use_helper_service.dart';

/// One-Time First-Use Explanatory Helper Card in Malayalam.
/// Appears ONLY on the user's first launch or feature interaction.
/// Permanently dismissed once viewed or tapped so it never pops up again.
class OneTimeMalayalamHelperCard extends StatefulWidget {
  final String featureKey;
  final String title;
  final String description;
  final List<String>? bulletPoints;
  final IconData icon;
  final Color accentColor;
  final String actionButtonText;
  final VoidCallback? onDismissed;
  final EdgeInsetsGeometry margin;

  const OneTimeMalayalamHelperCard({
    super.key,
    required this.featureKey,
    required this.title,
    required this.description,
    this.bulletPoints,
    this.icon = Icons.lightbulb_outline,
    this.accentColor = const Color(0xFF000080),
    this.actionButtonText = 'മനസ്സിലായി (Dismiss)',
    this.onDismissed,
    this.margin = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  });

  @override
  State<OneTimeMalayalamHelperCard> createState() =>
      _OneTimeMalayalamHelperCardState();
}

class _OneTimeMalayalamHelperCardState
    extends State<OneTimeMalayalamHelperCard> with SingleTickerProviderStateMixin {
  bool _isVisible = false;
  bool _isLoaded = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));

    _checkFirstUse();
  }

  Future<void> _checkFirstUse() async {
    final isFirst =
        await FirstUseHelperService.instance.isFirstUse(widget.featureKey);
    if (!mounted) return;
    setState(() {
      _isVisible = isFirst;
      _isLoaded = true;
    });
    if (isFirst) {
      _animController.forward();
    }
  }

  Future<void> _dismissPermanently() async {
    HapticFeedback.lightImpact();
    await _animController.reverse();
    if (!mounted) return;
    setState(() {
      _isVisible = false;
    });
    await FirstUseHelperService.instance.markAsDismissed(widget.featureKey);
    widget.onDismissed?.call();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoaded || !_isVisible) {
      return const SizedBox.shrink();
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          margin: widget.margin,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: widget.accentColor.withValues(alpha: 0.25),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.accentColor.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top colored banner accent strip
              Container(
                height: 4,
                decoration: BoxDecoration(
                  color: widget.accentColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row: Icon + Title + Close Button
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: widget.accentColor.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            widget.icon,
                            size: 18,
                            color: widget.accentColor,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: widget.accentColor,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18, color: Colors.grey),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          tooltip: 'മറയ്ക്കുക (Dismiss)',
                          onPressed: _dismissPermanently,
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    // Description text in fluent Malayalam
                    Text(
                      widget.description,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF334155),
                        height: 1.45,
                      ),
                    ),

                    // Bullet points (optional guidance steps)
                    if (widget.bulletPoints != null &&
                        widget.bulletPoints!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...widget.bulletPoints!.map((point) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2, right: 6),
                                child: Icon(
                                  Icons.check_circle_outline,
                                  size: 13,
                                  color: widget.accentColor,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  point,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF1E293B),
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],

                    const SizedBox(height: 10),

                    // Dismiss / Got It Action Button
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: widget.accentColor.withValues(alpha: 0.08),
                          foregroundColor: widget.accentColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.done_all, size: 16),
                        label: Text(
                          widget.actionButtonText,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: _dismissPermanently,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

