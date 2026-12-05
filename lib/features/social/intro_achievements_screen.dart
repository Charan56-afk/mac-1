import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Stunning multi-palette onboarding experience for CineSocial.
/// Each page has a distinct color world, layout (Ticket, Bento Grid, VIP Pass),
/// story-style top progress bars, and SafeArea flex sizing for any phone.
class IntroAchievementsScreen extends StatefulWidget {
  const IntroAchievementsScreen({super.key});

  @override
  State<IntroAchievementsScreen> createState() =>
      _IntroAchievementsScreenState();
}

class _IntroAchievementsScreenState extends State<IntroAchievementsScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const _themes = [
    _PageTheme(
      bgTop: Color(0xFF230812),
      bgBottom: Color(0xFF08050E),
      orbA: Color(0xFFFF4D00),
      orbB: Color(0xFFFF006E),
      ctaStart: Color(0xFFFF4D00),
      ctaEnd: Color(0xFFFF006E),
      ctaLabel: 'Step Inside',
    ),
    _PageTheme(
      bgTop: Color(0xFF061B24),
      bgBottom: Color(0xFF070919),
      orbA: Color(0xFF00F5D4),
      orbB: Color(0xFF3A86FF),
      ctaStart: Color(0xFF00F5D4),
      ctaEnd: Color(0xFF3A86FF),
      ctaLabel: 'Go 24/7',
    ),
    _PageTheme(
      bgTop: Color(0xFF1A0B2E),
      bgBottom: Color(0xFF090612),
      orbA: Color(0xFFFFD166),
      orbB: Color(0xFF9B5DE5),
      ctaStart: Color(0xFFFFD166),
      ctaEnd: Color(0xFFFF6B35),
      ctaLabel: 'Enter CineSocial',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToLogin() {
    Navigator.pushReplacementNamed(context, '/login');
  }

  void _next() {
    if (_currentPage < _themes.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } else {
      _goToLogin();
    }
  }

  void _prev() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _themes[_currentPage];

    return Scaffold(
      backgroundColor: t.bgBottom,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [t.bgTop, t.bgBottom],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // Ambient glowing color orbs that morph per page
            Positioned(
              top: -70,
              right: -60,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      t.orbA.withValues(alpha: 0.36),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 40,
              left: -80,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      t.orbB.withValues(alpha: 0.28),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            SafeArea(
              child: Column(
                children: [
                  // Top story-style progress bars + brand & Skip
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                    child: Column(
                      children: [
                        Row(
                          children: List.generate(_themes.length, (i) {
                            final active = i <= _currentPage;
                            return Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                height: 3.5,
                                margin: EdgeInsets.only(
                                  right: i < _themes.length - 1 ? 6 : 0,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  gradient: active
                                      ? LinearGradient(
                                          colors: [t.ctaStart, t.ctaEnd],
                                        )
                                      : null,
                                  color: active
                                      ? null
                                      : Colors.white.withValues(alpha: 0.16),
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.movie_filter_rounded,
                                  color: t.orbA,
                                  size: 20,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  'CINESOCIAL',
                                  style: GoogleFonts.bebasNeue(
                                    fontSize: 20,
                                    letterSpacing: 2.2,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            GestureDetector(
                              onTap: _goToLogin,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.16),
                                  ),
                                ),
                                child: Text(
                                  'Skip',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // 3 Distinct Page Experiences
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: (i) => setState(() => _currentPage = i),
                      children: [
                        _buildPosterTicketPage(),
                        _buildStarsBentoPage(),
                        _buildVipPerksPage(),
                      ],
                    ),
                  ),

                  // Bottom Navigation Dock
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Row(
                        children: [
                          if (_currentPage > 0) ...[
                            GestureDetector(
                              onTap: _prev,
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.08),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: GestureDetector(
                              onTap: _next,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 350),
                                height: 48,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [t.ctaStart, t.ctaEnd],
                                  ),
                                  borderRadius: BorderRadius.circular(26),
                                  boxShadow: [
                                    BoxShadow(
                                      color: t.ctaStart.withValues(alpha: 0.42),
                                      blurRadius: 16,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      t.ctaLabel,
                                      style: GoogleFonts.outfit(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: _currentPage == 1
                                            ? const Color(0xFF04141A)
                                            : Colors.white,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 18,
                                      color: _currentPage == 1
                                          ? const Color(0xFF04141A)
                                          : Colors.white,
                                    ),
                                  ],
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
          ],
        ),
      ),
    );
  }

  // ── PAGE 1: Editorial Poster + Cinema Ticket Pass (Crimson & Solar Ember) ──
  Widget _buildPosterTicketPage() {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight - 24,
            maxWidth: 420,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF006E).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFFF006E).withValues(alpha: 0.55),
                      ),
                    ),
                    child: Text(
                      'NOW PREMIERING · TOLLYWOOD HUB',
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.3,
                        color: const Color(0xFFFF5C9D),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ShaderMask(
                    shaderCallback: (b) => const LinearGradient(
                      colors: [Colors.white, Color(0xFFFFB703)],
                    ).createShader(b),
                    child: Text(
                      'LIGHTS.\nCAMERA.\nFANDOM.',
                      style: GoogleFonts.bebasNeue(
                        fontSize: 56,
                        height: 0.94,
                        letterSpacing: 2.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Trailers, live audio watch parties, box office charts & star clubs — all in one theatre.',
                    style: GoogleFonts.dmSans(
                      fontSize: 14,
                      color: Colors.white70,
                      height: 1.5,
                    ),
                  ),
                ],
              ),

              // Cinema Ticket Stub Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFFF4D00).withValues(alpha: 0.24),
                      const Color(0xFFFF006E).withValues(alpha: 0.14),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: const Color(0xFFFF4D00).withValues(alpha: 0.55),
                    width: 1.2,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _statChip('2M+', 'FANS', const Color(0xFFFFB703)),
                        _statChip('500+', 'FILMS', const Color(0xFFFF4D00)),
                        _statChip('50+', 'STARS', const Color(0xFFFF006E)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Divider(color: Colors.white.withValues(alpha: 0.14)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.confirmation_number_rounded,
                          color: Color(0xFFFFB703),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ADMIT ONE · ALL-ACCESS PASS',
                            style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                        ),
                        Text(
                          'FREE',
                          style: GoogleFonts.orbitron(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF00F5D4),
                          ),
                        ),
                      ],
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

  Widget _statChip(String value, String label, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.bebasNeue(
            fontSize: 28,
            color: color,
            letterSpacing: 1,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: Colors.white60,
          ),
        ),
      ],
    );
  }

  // ── PAGE 2: 2x2 Bento Star Mosaic (Electric Teal, Cyan & Cobalt) ───────────
  Widget _buildStarsBentoPage() {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight - 24,
            maxWidth: 420,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'FOLLOW THE ICONS',
                    style: GoogleFonts.outfit(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                      color: const Color(0xFF00F5D4),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Every Hero. Every Era.',
                    style: GoogleFonts.outfit(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.05,
                children: const [
                  _BentoTile(
                    name: 'Pawan Kalyan',
                    tag: 'POWER STAR',
                    accent: Color(0xFF9B5DE5),
                    icon: Icons.bolt_rounded,
                  ),
                  _BentoTile(
                    name: 'Jr NTR',
                    tag: 'YOUNG TIGER',
                    accent: Color(0xFF00F5D4),
                    icon: Icons.local_fire_department_rounded,
                  ),
                  _BentoTile(
                    name: 'Prabhas',
                    tag: 'REBEL STAR',
                    accent: Color(0xFFFF6B35),
                    icon: Icons.shield_rounded,
                  ),
                  _BentoTile(
                    name: 'Chiranjeevi',
                    tag: 'MEGA STAR',
                    accent: Color(0xFF3A86FF),
                    icon: Icons.star_rounded,
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF00F5D4).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF00F5D4).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.graphic_eq_rounded,
                      color: Color(0xFF00F5D4),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Live fan rooms, FDFS reactions & real-time box office trackers.',
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.88),
                        ),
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

  // ── PAGE 3: 24/7 Media Pass & Colorful Media Grid (Violet & Gold) ─────────
  Widget _buildVipPerksPage() {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight - 24,
            maxWidth: 420,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Holographic 24/7 Media Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF7B2CBF),
                      Color(0xFF3A0CA3),
                      Color(0xFF240046),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFFFFD166).withValues(alpha: 0.65),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF9B5DE5).withValues(alpha: 0.32),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFFFFD166).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFFFD166),
                            ),
                          ),
                          child: Text(
                            '24/7 MEDIA PASS',
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                              color: const Color(0xFFFFD166),
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.live_tv_rounded,
                          color: Color(0xFFFFD166),
                          size: 28,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '24/7 on the\nMedia.',
                      style: GoogleFonts.outfit(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Non-stop reels, trailer drops, live watch parties & cinema buzz around the clock.',
                      style: GoogleFonts.dmSans(
                        fontSize: 13,
                        height: 1.45,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),

              // 2x2 Media Feature Grid (fills width evenly)
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.35,
                children: const [
                  _MediaTile('24/7 Reels', Icons.play_circle_fill_rounded,
                      Color(0xFFFF6B35)),
                  _MediaTile('Live Streams', Icons.podcasts_rounded,
                      Color(0xFF00F5D4)),
                  _MediaTile('Trailer Drops', Icons.movie_creation_rounded,
                      Color(0xFFFFD166)),
                  _MediaTile('FDFS Buzz', Icons.flash_on_rounded,
                      Color(0xFFFF006E)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BentoTile extends StatelessWidget {
  final String name;
  final String tag;
  final Color accent;
  final IconData icon;

  const _BentoTile({
    required this.name,
    required this.tag,
    required this.accent,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.24),
            accent.withValues(alpha: 0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accent.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                tag,
                style: GoogleFonts.outfit(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MediaTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _MediaTile(this.label, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _PageTheme {
  final Color bgTop;
  final Color bgBottom;
  final Color orbA;
  final Color orbB;
  final Color ctaStart;
  final Color ctaEnd;
  final String ctaLabel;

  const _PageTheme({
    required this.bgTop,
    required this.bgBottom,
    required this.orbA,
    required this.orbB,
    required this.ctaStart,
    required this.ctaEnd,
    required this.ctaLabel,
  });
}
