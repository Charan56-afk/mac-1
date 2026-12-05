import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/features/social/intro_achievements_screen.dart';
import 'package:flutter_application_1/features/auth/profile_setup_screen.dart';

const Color _orchid = Color(0xFFAF69EE);

class _Star {
  final double x;
  final double y;
  final double vx;
  final double vy;
  final double radius;
  final double speed;
  final double phase;
  final Color color;

  const _Star({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.speed,
    required this.phase,
    required this.color,
  });
}

class _FloatStar {
  final double baseX;
  final double baseY;
  final double ampX;
  final double ampY;
  final double freqX;
  final double freqY;
  final double radius;
  final double phase;
  final bool isBokeh;
  final Color color;

  const _FloatStar({
    required this.baseX,
    required this.baseY,
    required this.ampX,
    required this.ampY,
    required this.freqX,
    required this.freqY,
    required this.radius,
    required this.phase,
    required this.isBokeh,
    required this.color,
  });
}

/// Pure Black Orchid (#AF69EE) Moving Starfield Splash Screen.
/// Features:
/// - Drifting & shooting Orchid (#AF69EE) stars moving across the full screen
///   and passing directly through the CINESOCIAL letters.
/// - Unique Orbital-Spiral -> Hollow Orchid Outline -> Solid White Morph
///   letter animation.
/// - "DOLBY DIGITAL · 70 MM" above the Orchid loading bar.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const String _brand = 'CINESOCIAL';

  late final AnimationController _masterCtrl;
  late final AnimationController _starCtrl;
  late final List<_Star> _stars;
  late final List<_FloatStar> _floatStars;

  Widget? _nextPage;

  @override
  void initState() {
    super.initState();
    _generateStarsAndStreaks();

    _masterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _starCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();

    _masterCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && _nextPage != null) {
        _go(_nextPage!);
      }
    });

    _loadPrefs();
    _masterCtrl.forward();
  }

  void _generateStarsAndStreaks() {
    final rng = math.Random(42);
    const palette = [
      _orchid,
      Color(0xFFC99AF5),
      Color(0xFFE8D5FF),
      Colors.white,
    ];

    // 95 crisp twinkling background stars
    _stars = List.generate(95, (i) {
      return _Star(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        vx: (rng.nextDouble() - 0.5) * 0.04,
        vy: (rng.nextDouble() - 0.5) * 0.04,
        radius: rng.nextDouble() * 1.2 + 0.4,
        speed: rng.nextDouble() * 1.6 + 0.6,
        phase: rng.nextDouble() * 2 * math.pi,
        color: palette[i % palette.length],
      );
    });

    // 32 soft floating Orchid (#AF69EE) firefly/bokeh stars drifting gently in sine waves
    _floatStars = List.generate(32, (i) {
      final isBokeh = i % 3 == 0;
      return _FloatStar(
        baseX: rng.nextDouble(),
        baseY: rng.nextDouble(),
        ampX: rng.nextDouble() * 0.06 + 0.02,
        ampY: rng.nextDouble() * 0.06 + 0.02,
        freqX: (rng.nextInt(2) + 1).toDouble(),
        freqY: (rng.nextInt(2) + 1).toDouble(),
        radius: isBokeh ? (rng.nextDouble() * 2.5 + 2.2) : (rng.nextDouble() * 1.2 + 0.9),
        phase: rng.nextDouble() * 2 * math.pi,
        isBokeh: isBokeh,
        color: palette[i % palette.length],
      );
    });
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    final profileComplete = prefs.getBool('profileComplete') ?? false;
    Widget page;
    if (isLoggedIn && profileComplete) {
      page = const MainScreen();
    } else if (isLoggedIn && !profileComplete) {
      final name = prefs.getString('userName') ?? '';
      final email = prefs.getString('userEmail') ?? '';
      final handle = prefs.getString('userHandle') ?? '';
      final avatar = prefs.getString('profile_avatar') ?? '';
      page = ProfileSetupScreen(
        userId: handle,
        initialName: name,
        initialEmail: email,
        initialAvatar: avatar,
      );
    } else {
      page = const IntroAchievementsScreen();
    }
    _nextPage = page;
    if (mounted && _masterCtrl.status == AnimationStatus.completed) {
      _go(page);
    }
  }

  void _go(Widget page) {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, a, _, c) => FadeTransition(opacity: a, child: c),
        transitionDuration: const Duration(milliseconds: 550),
      ),
    );
  }

  @override
  void dispose() {
    _masterCtrl.dispose();
    _starCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Pure black sky + drifting Orchid stars everywhere
          AnimatedBuilder(
            animation: _starCtrl,
            builder: (_, _) => CustomPaint(
              size: size,
              painter: _OrchidStarsPainter(
                stars: _stars,
                time: _starCtrl.value,
              ),
            ),
          ),

          // 2. Center "CINESOCIAL" — Orbital Vortex -> Hollow Neon Orchid Outline -> Solid Morph
          Center(
            child: AnimatedBuilder(
              animation: _masterCtrl,
              builder: (_, _) {
                final t = _masterCtrl.value;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(_brand.length, (i) {
                    // Staggered orbital assembly (0.0 -> 0.56)
                    final start = i * 0.032;
                    final end = (start + 0.38).clamp(0.0, 0.72);
                    final raw = ((t - start) / (end - start)).clamp(0.0, 1.0);
                    final orbitCurve = Curves.easeOutCubic.transform(raw);
                    final fade = Curves.easeOut.transform(
                      (raw * 1.8).clamp(0.0, 1.0),
                    );

                    // Spiral orbit converging from wide circle into exact letter slot
                    final orbitRadius = (1.0 - orbitCurve) * 130.0;
                    final orbitAngle =
                        (i * 0.65) + (1.0 - orbitCurve) * math.pi * 1.6;
                    final dx = math.cos(orbitAngle) * orbitRadius;
                    final dy = math.sin(orbitAngle) * orbitRadius;

                    // Outline -> Solid white morph right as each letter locks (0.45 -> 0.78)
                    final fillT = ((t - (0.36 + i * 0.028)) / 0.18)
                        .clamp(0.0, 1.0);

                    // Subtle glitch/slice flash during morph
                    final sliceShift =
                        (fillT > 0.05 && fillT < 0.75) ? (i.isEven ? -3.0 : 3.0) : 0.0;

                    final letterStyle = GoogleFonts.cinzel(
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3.0,
                    );

                    return Opacity(
                      opacity: fade,
                      child: Transform.translate(
                        offset: Offset(dx + sliceShift, dy),
                        child: Transform.scale(
                          scale: 0.45 + 0.55 * orbitCurve,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1.5),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Hollow Orchid neon outline
                                Text(
                                  _brand[i],
                                  style: letterStyle.copyWith(
                                    foreground: Paint()
                                      ..style = PaintingStyle.stroke
                                      ..strokeWidth = 1.6
                                      ..color = _orchid.withValues(
                                          alpha: 1.0 - fillT * 0.4),
                                    shadows: [
                                      Shadow(
                                        color: _orchid.withValues(alpha: 0.85),
                                        blurRadius: 16,
                                      ),
                                    ],
                                  ),
                                ),
                                // Solid luminous white fill fading in after lock
                                Opacity(
                                  opacity: fillT,
                                  child: Text(
                                    _brand[i],
                                    style: letterStyle.copyWith(
                                      color: Colors.white,
                                      shadows: [
                                        Shadow(
                                          color: _orchid.withValues(alpha: 0.7),
                                          blurRadius: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                );
              },
            ),
          ),

          // 3. Foreground soft floating Orchid (#AF69EE) firefly/bokeh stars drifting gently
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _starCtrl,
              builder: (_, _) => CustomPaint(
                size: size,
                painter: _FloatingOrchidPainter(
                  floatStars: _floatStars,
                  time: _starCtrl.value,
                ),
              ),
            ),
          ),

          // 4. Bottom "DOLBY DIGITAL · 70 MM" above Orchid loading bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: AnimatedBuilder(
              animation: _masterCtrl,
              builder: (_, _) {
                final progress = Curves.easeInOut.transform(
                  (_masterCtrl.value / 0.95).clamp(0.0, 1.0),
                );
                final specOpacity = Curves.easeOut.transform(
                  ((_masterCtrl.value - 0.25) / 0.30).clamp(0.0, 1.0),
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: specOpacity,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'DOLBY DIGITAL',
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.6,
                              color: Colors.white70,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Container(
                              width: 4,
                              height: 4,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: _orchid,
                              ),
                            ),
                          ),
                          Text(
                            '70 MM',
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.6,
                              color: _orchid,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: 170,
                      height: 3,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 170 * progress,
                          height: 3,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [_orchid, Colors.white, _orchid],
                            ),
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: [
                              BoxShadow(
                                color: _orchid.withValues(alpha: 0.8),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OrchidStarsPainter extends CustomPainter {
  final List<_Star> stars;
  final double time;

  _OrchidStarsPainter({required this.stars, required this.time});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);

    for (final star in stars) {
      final px = ((star.x + star.vx * time) % 1.0) * size.width;
      final py = ((star.y + star.vy * time) % 1.0) * size.height;
      final twinkle = 0.35 +
          0.65 *
              (0.5 +
                  0.5 * math.sin(time * 2 * math.pi * star.speed + star.phase));

      final glowPaint = Paint()
        ..color = star.color.withValues(alpha: twinkle * 0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, star.radius * 2.8);
      canvas.drawCircle(Offset(px, py), star.radius * 2.1, glowPaint);

      final corePaint = Paint()
        ..color = star.color.withValues(alpha: twinkle);
      canvas.drawCircle(Offset(px, py), star.radius, corePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OrchidStarsPainter old) => old.time != time;
}

class _FloatingOrchidPainter extends CustomPainter {
  final List<_FloatStar> floatStars;
  final double time;

  _FloatingOrchidPainter({required this.floatStars, required this.time});

  @override
  void paint(Canvas canvas, Size size) {
    final t = time * 2 * math.pi;

    for (final s in floatStars) {
      final x = (s.baseX + math.sin(t * s.freqX + s.phase) * s.ampX) * size.width;
      final y = (s.baseY + math.cos(t * s.freqY + s.phase) * s.ampY) * size.height;
      final pulse = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 2 + s.phase));

      if (s.isBokeh) {
        // Dreamy blurred Orchid bokeh orb
        final bokehPaint = Paint()
          ..color = s.color.withValues(alpha: 0.24 * pulse)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.radius * 2.8);
        canvas.drawCircle(Offset(x, y), s.radius * 2.2, bokehPaint);

        final innerPaint = Paint()
          ..color = s.color.withValues(alpha: 0.55 * pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
        canvas.drawCircle(Offset(x, y), s.radius * 0.85, innerPaint);
      } else {
        // Crisp glowing Orchid firefly dot
        final haloPaint = Paint()
          ..color = s.color.withValues(alpha: 0.55 * pulse)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.radius * 3.0);
        canvas.drawCircle(Offset(x, y), s.radius * 2.0, haloPaint);
        canvas.drawCircle(
          Offset(x, y),
          s.radius * 0.7,
          Paint()..color = Colors.white.withValues(alpha: 0.9 * pulse),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FloatingOrchidPainter old) => old.time != time;
}
