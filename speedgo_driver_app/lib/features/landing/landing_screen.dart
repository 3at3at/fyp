import 'package:flutter/material.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen>
    with TickerProviderStateMixin {
  late AnimationController _logoController;
  late AnimationController _glowController;
  late AnimationController _ctaController;
  late AnimationController _exitController;

  late Animation<double> _logoScale;
  late Animation<double> _logoOpacity;
  late Animation<double> _glowPulse;
  late Animation<Offset> _ctaSlide;
  late Animation<double> _ctaOpacity;
  late Animation<Offset> _pageExitSlide;

  @override
  void initState() {
    super.initState();
    _logoController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _glowController = AnimationController(
      duration: const Duration(milliseconds: 1800),
      vsync: this,
    )..repeat(reverse: true);
    _ctaController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _exitController = AnimationController(
      duration: const Duration(milliseconds: 450),
      vsync: this,
    );

    _logoScale = CurvedAnimation(
      parent: _logoController,
      curve: Curves.elasticOut,
    );
    _logoOpacity = CurvedAnimation(
      parent: _logoController,
      curve: Curves.easeOut,
    );
    _glowPulse = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );
    _ctaSlide = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _ctaController, curve: Curves.easeOutCubic),
    );
    _ctaOpacity = CurvedAnimation(parent: _ctaController, curve: Curves.easeIn);
    _pageExitSlide = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -1), // slide page upward on exit
    ).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeInCubic),
    );

    _logoController.forward();
    Future.delayed(const Duration(milliseconds: 600), _ctaController.forward);
  }

  @override
  void dispose() {
    _logoController.dispose();
    _glowController.dispose();
    _ctaController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  void _goNext() {
    _exitController.forward().whenComplete(() {
      Navigator.of(context).pushReplacementNamed('/');
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = const Color(0xFF3498DB);
    final Color dark = const Color(0xFF2C3E50);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SlideTransition(
        position: _pageExitSlide,
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFEAF4FF), Colors.white],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _glowPulse,
                  builder: (context, child) {
                    return CustomPaint(
                      painter: _GlowPainter(
                        color: primary.withOpacity(
                          0.15 + 0.10 * _glowPulse.value,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ScaleTransition(
                      scale: _logoScale,
                      child: FadeTransition(
                        opacity: _logoOpacity,
                        child: Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: primary.withOpacity(0.08),
                            border: Border.all(
                              color: primary.withOpacity(0.3),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: primary.withOpacity(0.25),
                                blurRadius: 24,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.motorcycle,
                            color: primary,
                            size: 68,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'SpeedGo',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: dark,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Fast. Safe. Reliable.',
                      style: TextStyle(
                        fontSize: 14,
                        color: dark.withOpacity(0.6),
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 48),
                    SlideTransition(
                      position: _ctaSlide,
                      child: FadeTransition(
                        opacity: _ctaOpacity,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32.0),
                          child: SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primary,
                                foregroundColor: Colors.white,
                                elevation: 8,
                                shadowColor: primary.withOpacity(0.4),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              onPressed: _goNext,
                              child: const Text(
                                "Let's SpeedGo",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  final Color color;

  _GlowPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint =
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30);
    final Offset centerTop = Offset(size.width * 0.25, size.height * 0.2);
    final Offset centerBottom = Offset(size.width * 0.75, size.height * 0.85);
    canvas.drawCircle(centerTop, 120, paint);
    canvas.drawCircle(centerBottom, 160, paint);
  }

  @override
  bool shouldRepaint(covariant _GlowPainter oldDelegate) =>
      oldDelegate.color != color;
}

// Placeholder that immediately routes to '/'
// (No longer used) _NextRoutePlaceholder removed; we animate out then navigate
