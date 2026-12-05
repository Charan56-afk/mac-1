import 'dart:ui';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/services/http_cache_service.dart';
import 'package:flutter_application_1/widgets/cine_share_sheet.dart';
import 'package:flutter_application_1/widgets/cine_custom_share_icon.dart';

// ─── Design Tokens ────────────────────────────────────────────────────────────
const _kBg        = Color(0xFF080810);
const _kCard      = Color(0xFF131224);
const _kBorder    = Color(0xFF1E1C33);

const _kViolet    = Color(0xFF8B5CF6);
const _kRose      = Color(0xFFE11D74);
const _kAmber     = Color(0xFFF59E0B);
const _kEmerald   = Color(0xFF10B981);
const _kSky       = Color(0xFF38BDF8);
const _kOrange    = Color(0xFFFF6B35);

const _kPalette   = [_kViolet, _kRose, _kSky, _kAmber, _kEmerald, _kOrange];

Color _accent(int i) => _kPalette[i % _kPalette.length];

// ─────────────────────────────────────────────────────────────────────────────
// ROOT SCREEN
// ─────────────────────────────────────────────────────────────────────────────
class TheatreResponsesScreen extends StatefulWidget {
  const TheatreResponsesScreen({super.key});
  @override
  State<TheatreResponsesScreen> createState() => _TheatreResponsesScreenState();
}

class _TheatreResponsesScreenState extends State<TheatreResponsesScreen>
    with TickerProviderStateMixin {
  List<Map<String, dynamic>> _data   = [];
  bool   _loading  = true;
  String _query    = '';
  String _filter   = 'All';
  final  _searchCtrl = TextEditingController();
  late AnimationController _shimmerAnim;
  late AnimationController _bgAnim;

  @override
  void initState() {
    super.initState();
    _shimmerAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
      ..repeat();
    _bgAnim = AnimationController(vsync: this, duration: const Duration(seconds: 8))
      ..repeat(reverse: true);
    _fetch();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _shimmerAnim.dispose();
    _bgAnim.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    try {
      final res = await HttpCacheService.get(Uri.parse('$baseUrl/api/theatre-responses'));
      if (res.statusCode == 200 && mounted) {
        final list = json.decode(res.body) as List;
        setState(() {
          _data = list.asMap().entries.map((e) {
            final j  = e.value;
            final c  = _accent(e.key);
            return {
              'movie':    j['movie']    ?? '',
              'theatre':  j['theatre']  ?? '',
              'city':     j['city']     ?? '',
              'response': j['response'] ?? '',
              'rating':   (j['rating']  ?? 0.0) as num,
              'crowd':    j['crowd']    ?? '',
              'emoji':    j['emoji']    ?? '🎬',
              'color':    c,
              'time':     j['time']     ?? '',
              'videos':   j['videos']   ?? [],
              'idx':      e.key,
            };
          }).toList();
          _loading = false;
        });
      } else {
        if (mounted) setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered => _data.where((r) {
    final q     = _query.toLowerCase();
    final match = q.isEmpty ||
        r['movie'].toString().toLowerCase().contains(q)   ||
        r['theatre'].toString().toLowerCase().contains(q) ||
        r['city'].toString().toLowerCase().contains(q);
    if (!match) return false;
    switch (_filter) {
      case 'Top Rated':  return r['rating'].toDouble() >= 4.5;
      case 'Housefull':
        final c = r['crowd'].toString().toLowerCase();
        return c.contains('houseful') || c.contains('packed') || c.contains('sold');
      case 'With Videos': return (r['videos'] as List).isNotEmpty;
      default: return true;
    }
  }).toList();

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _kBg,
        body: Stack(children: [
          // Animated nebula background
          AnimatedBuilder(
            animation: _bgAnim,
            builder: (_, _) => CustomPaint(
              painter: _NebulaPainter(_bgAnim.value),
              size: MediaQuery.of(context).size,
            ),
          ),

          CustomScrollView(slivers: [
            // ── App Bar ────────────────────────────────────────────────────
            SliverAppBar(
              pinned:          true,
              expandedHeight:  180,
              backgroundColor: Colors.transparent,
              elevation:       0,
              leading: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  margin: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    shape:  BoxShape.circle,
                    color:  Colors.white.withValues(alpha: 0.06),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  child: const Icon(Icons.arrow_back_ios_new,
                      color: Colors.white, size: 15),
                ),
              ),
              flexibleSpace: FlexibleSpaceBar(
                background: _CinemaHeader(anim: _bgAnim),
              ),
            ),

            // ── Search Bar ─────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: _SearchBar(
                  controller: _searchCtrl,
                  onChanged:  (v) => setState(() => _query = v),
                  onClear: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                ),
              ),
            ),

            // ── Filter Chips ───────────────────────────────────────────────
            SliverToBoxAdapter(
              child: _FilterRow(
                current:   _filter,
                onChanged: (f) => setState(() => _filter = f),
              ),
            ),

            // ── Stats Banner ───────────────────────────────────────────────
            if (!_loading && _data.isNotEmpty)
              SliverToBoxAdapter(child: _StatsBanner(data: _data)),

            // ── Content ────────────────────────────────────────────────────
            if (_loading)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 60),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => _ShimmerCard(anim: _shimmerAnim),
                    childCount: 5,
                  ),
                ),
              )
            else if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('🎭', style: const TextStyle(fontSize: 52)),
                    const SizedBox(height: 12),
                    Text('No responses found',
                        style: GoogleFonts.outfit(
                            color: Colors.white38, fontSize: 16,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 80),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _ResponseCard(
                      data:  items[i],
                      index: i,
                      onTap: () => _openDetail(ctx, items[i]),
                    ),
                    childCount: items.length,
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }

  void _openDetail(BuildContext ctx, Map<String, dynamic> data) {
    Navigator.push(ctx, PageRouteBuilder(
      pageBuilder: (_, anim, secondary) => FadeTransition(
        opacity: anim,
        child: _DetailPage(data: data),
      ),
      transitionDuration: const Duration(milliseconds: 320),
    ));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CINEMA HEADER
// ─────────────────────────────────────────────────────────────────────────────
class _CinemaHeader extends StatelessWidget {
  final AnimationController anim;
  const _CinemaHeader({required this.anim});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF1A0A3A), Color(0xFF0C0820), Color(0xFF080810)],
        ),
      ),
      child: Stack(children: [
        // Film holes top
        Positioned(
          top: 0, left: 0, right: 0,
          child: _FilmStrip(),
        ),
        // Film holes bottom
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: _FilmStrip(),
        ),
        // Big background icon
        Positioned(
          right: -10, top: 10,
          child: Icon(Icons.movie_creation_rounded,
              size: 180, color: Colors.white.withValues(alpha: 0.025)),
        ),
        // Content
        Positioned(
          left: 20, bottom: 30,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Live pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _kRose.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _kRose.withValues(alpha: 0.4)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 6, height: 6,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle, color: _kRose,
                      boxShadow: [BoxShadow(color: _kRose, blurRadius: 6)],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('LIVE REACTIONS',
                      style: GoogleFonts.outfit(
                          color: _kRose, fontSize: 9,
                          fontWeight: FontWeight.w900, letterSpacing: 2.5)),
                ]),
              ),
              const SizedBox(height: 10),
              ShaderMask(
                shaderCallback: (b) => const LinearGradient(
                  colors: [Colors.white, Color(0xFFCBB5FF)],
                ).createShader(b),
                child: Text('THEATRE\nRESPONSES',
                    style: GoogleFonts.outfit(
                        color: Colors.white, fontSize: 32,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5, height: 1.05)),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _FilmStrip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(22, (_) => Expanded(
        child: Container(
          height: 12,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      )),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SEARCH BAR
// ─────────────────────────────────────────────────────────────────────────────
class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  const _SearchBar({required this.controller, required this.onChanged, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _kViolet.withValues(alpha: 0.2)),
          ),
          child: TextField(
            controller:  controller,
            style:       GoogleFonts.outfit(color: Colors.white, fontSize: 14),
            onChanged:   onChanged,
            decoration: InputDecoration(
              hintText:   'Search movie, theatre, city…',
              hintStyle:  GoogleFonts.outfit(color: Colors.white30, fontSize: 14),
              prefixIcon: Icon(Icons.search_rounded, color: _kViolet, size: 20),
              suffixIcon: controller.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white30, size: 16),
                      onPressed: onClear)
                  : null,
              border:          InputBorder.none,
              contentPadding:  const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FILTER ROW
// ─────────────────────────────────────────────────────────────────────────────
class _FilterRow extends StatelessWidget {
  final String current;
  final ValueChanged<String> onChanged;

  static const _tabs = ['All', 'Top Rated', 'Housefull', 'With Videos'];
  static const _icons = {
    'All':         Icons.apps_rounded,
    'Top Rated':   Icons.workspace_premium_rounded,
    'Housefull':   Icons.local_fire_department_rounded,
    'With Videos': Icons.play_circle_rounded,
  };
  static const _colors = {
    'All':         _kViolet,
    'Top Rated':   _kAmber,
    'Housefull':   _kRose,
    'With Videos': _kSky,
  };

  const _FilterRow({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        itemCount: _tabs.length,
        itemBuilder: (_, i) {
          final tab  = _tabs[i];
          final sel  = current == tab;
          final col  = _colors[tab]!;
          return GestureDetector(
            onTap: () => onChanged(tab),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: sel
                    ? LinearGradient(
                        colors: [col, col.withValues(alpha: 0.6)],
                        begin: Alignment.topLeft, end: Alignment.bottomRight,
                      )
                    : null,
                color: sel ? null : Colors.white.withValues(alpha: 0.04),
                border: Border.all(
                  color: sel ? col : Colors.white.withValues(alpha: 0.08),
                  width: 1,
                ),
                boxShadow: sel
                    ? [BoxShadow(color: col.withValues(alpha: 0.35),
                                 blurRadius: 14, spreadRadius: -2)]
                    : null,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(_icons[tab], size: 13,
                    color: sel ? Colors.white : Colors.white54),
                const SizedBox(width: 5),
                Text(tab,
                    style: GoogleFonts.outfit(
                        color: sel ? Colors.white : Colors.white54,
                        fontSize: 11.5, fontWeight: FontWeight.w800)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STATS BANNER
// ─────────────────────────────────────────────────────────────────────────────
class _StatsBanner extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  const _StatsBanner({required this.data});

  @override
  Widget build(BuildContext context) {
    final totalRating   = data.fold<double>(0, (s, r) => s + r['rating'].toDouble());
    final avgRating     = data.isEmpty ? 0.0 : totalRating / data.length;
    final withVideos    = data.where((r) => (r['videos'] as List).isNotEmpty).length;
    final housefull     = data.where((r) {
      final c = r['crowd'].toString().toLowerCase();
      return c.contains('houseful') || c.contains('packed');
    }).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [_kViolet.withValues(alpha: 0.12), _kRose.withValues(alpha: 0.06)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          border: Border.all(color: _kViolet.withValues(alpha: 0.18)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _StatItem('${data.length}',   'Theatres', Icons.theaters_rounded,    _kViolet),
            _Divider(),
            _StatItem(avgRating.toStringAsFixed(1), 'Avg Rating', Icons.star_rounded, _kAmber),
            _Divider(),
            _StatItem('$housefull',  'Housefull', Icons.local_fire_department_rounded, _kRose),
            _Divider(),
            _StatItem('$withVideos', 'Videos',    Icons.videocam_rounded,            _kSky),
          ],
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value, label;
  final IconData icon;
  final Color color;
  const _StatItem(this.value, this.label, this.icon, this.color);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: color, size: 16),
      const SizedBox(height: 4),
      Text(value, style: GoogleFonts.outfit(
          color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
      Text(label, style: GoogleFonts.outfit(
          color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.w600)),
    ],
  );
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 1, height: 36,
    color: Colors.white.withValues(alpha: 0.08),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// SHIMMER CARD
// ─────────────────────────────────────────────────────────────────────────────
class _ShimmerCard extends StatelessWidget {
  final AnimationController anim;
  const _ShimmerCard({required this.anim});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: anim,
      builder: (_, _) {
        final shimmer = LinearGradient(
          begin: Alignment(-1.5 + anim.value * 3, 0),
          end:   Alignment(-0.5 + anim.value * 3, 0),
          colors: [
            Colors.white.withValues(alpha: 0.04),
            Colors.white.withValues(alpha: 0.10),
            Colors.white.withValues(alpha: 0.04),
          ],
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          height: 160,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: shimmer,
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RESPONSE CARD  (completely new cinema-reel design)
// ─────────────────────────────────────────────────────────────────────────────
class _ResponseCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final int index;
  final VoidCallback onTap;
  const _ResponseCard({required this.data, required this.index, required this.onTap});

  @override
  State<_ResponseCard> createState() => _ResponseCardState();
}

class _ResponseCardState extends State<_ResponseCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ac;
  late Animation<double>   _scale, _fade;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    final delay = (widget.index * 60).clamp(0, 400);
    Future.delayed(Duration(milliseconds: delay), () { if (mounted) _ac.forward(); });
    _fade  = CurvedAnimation(parent: _ac, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.93, end: 1.0)
        .animate(CurvedAnimation(parent: _ac, curve: Curves.easeOutBack));
  }

  @override
  void dispose() { _ac.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final d         = widget.data;
    final Color acc = d['color'] as Color;
    final double rt = d['rating'].toDouble();
    final List vids = d['videos'] as List? ?? [];
    final bool hf   = d['crowd'].toString().toLowerCase().contains('houseful') ||
                      d['crowd'].toString().toLowerCase().contains('packed');

    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        child: GestureDetector(
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _hovered = true),
          onTapCancel: ()=> setState(() => _hovered = false),
          onTapUp: (_)   => setState(() => _hovered = false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin:  const EdgeInsets.only(bottom: 16),
            transform: Matrix4.identity()
              ..scaleByDouble(_hovered ? 0.975 : 1.0, _hovered ? 0.975 : 1.0, 1.0, 1.0),
            transformAlignment: Alignment.center,
            decoration: BoxDecoration(
              color: _kCard,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: _hovered ? acc.withValues(alpha: 0.5) : _kBorder,
              ),
              boxShadow: [
                BoxShadow(
                  color: acc.withValues(alpha: _hovered ? 0.2 : 0.08),
                  blurRadius: 24, offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // ── TOP BANNER ─────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  gradient: LinearGradient(
                    colors: [acc.withValues(alpha: 0.22), acc.withValues(alpha: 0.06)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                ),
                child: Row(children: [
                  // Emoji in circle
                  Container(
                    width: 54, height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: acc.withValues(alpha: 0.15),
                      border: Border.all(color: acc.withValues(alpha: 0.3), width: 1.5),
                    ),
                    child: Center(child: Text(d['emoji'],
                        style: const TextStyle(fontSize: 26))),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d['movie'],
                        style: GoogleFonts.outfit(
                            color: Colors.white, fontSize: 17,
                            fontWeight: FontWeight.w900, height: 1.2),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Row(children: [
                      Icon(Icons.theaters_rounded, color: acc, size: 11),
                      const SizedBox(width: 4),
                      Expanded(child: Text(d['theatre'],
                          style: GoogleFonts.outfit(
                              color: acc, fontSize: 11.5,
                              fontWeight: FontWeight.w700),
                          maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ]),
                  ])),
                  const SizedBox(width: 8),
                  // Rating badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: _kAmber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _kAmber.withValues(alpha: 0.35)),
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.star_rounded, color: _kAmber, size: 16),
                      const SizedBox(height: 2),
                      Text(rt.toStringAsFixed(1),
                          style: GoogleFonts.outfit(
                              color: _kAmber, fontSize: 14,
                              fontWeight: FontWeight.w900)),
                    ]),
                  ),
                ]),
              ),

              // ── ACCENT LINE ────────────────────────────────────────────
              Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [acc, acc.withValues(alpha: 0.0)],
                  ),
                ),
              ),

              // ── BODY ───────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Stars
                  Row(children: [
                    ...List.generate(5, (i) => Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: Icon(
                        i < rt.round()
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: i < rt.round() ? _kAmber : Colors.white12,
                        size: 14),
                    )),
                    const SizedBox(width: 8),
                    Text('${rt.toStringAsFixed(1)} / 5',
                        style: GoogleFonts.outfit(
                            color: Colors.white38, fontSize: 11,
                            fontWeight: FontWeight.w700)),
                    const Spacer(),
                    if (hf)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _kRose.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _kRose.withValues(alpha: 0.4)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.local_fire_department_rounded,
                              color: _kRose, size: 11),
                          const SizedBox(width: 3),
                          Text('HOUSEFULL',
                              style: GoogleFonts.outfit(
                                  color: _kRose, fontSize: 9,
                                  fontWeight: FontWeight.w900)),
                        ]),
                      ),
                  ]),
                  const SizedBox(height: 10),

                  // Response quote
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    decoration: BoxDecoration(
                      color: acc.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border(
                        left: BorderSide(color: acc, width: 3),
                      ),
                    ),
                    child: Text(d['response'],
                        style: GoogleFonts.outfit(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontSize: 13, height: 1.5),
                        maxLines: 3, overflow: TextOverflow.ellipsis),
                  ),
                ],
              )),

              // ── FOOTER ─────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Row(children: [
                  Icon(Icons.location_on_rounded,
                      color: Colors.white24, size: 12),
                  const SizedBox(width: 4),
                  Expanded(child: Text(
                    '${d['city']}  ·  ${d['time']}',
                    style: GoogleFonts.outfit(color: Colors.white30, fontSize: 11),
                  )),
                  if (vids.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _kSky.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _kSky.withValues(alpha: 0.3)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.play_circle_rounded, color: _kSky, size: 12),
                        const SizedBox(width: 4),
                        Text('${vids.length} clips',
                            style: GoogleFonts.outfit(
                                color: _kSky, fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                  ],
                  GestureDetector(
                    onTap: () {
                      CineShareSheet.show(
                        context,
                        sharedItem: {
                          'itemType': 'theatre_response',
                          'title': '${d['movie']} @ ${d['theatre']} (${d['city']})',
                        },
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.12),
                        border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.3)),
                      ),
                      child: CineCustomShareIcon(
                        size: 12,
                        color: const Color(0xFF00F0FF),
                        style: CineShareIconStyle.iosBoxArrow,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: acc.withValues(alpha: 0.12),
                      border: Border.all(color: acc.withValues(alpha: 0.3)),
                    ),
                    child: Icon(Icons.arrow_forward_rounded, color: acc, size: 12),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// DETAIL PAGE
// ─────────────────────────────────────────────────────────────────────────────
class _DetailPage extends StatelessWidget {
  final Map<String, dynamic> data;
  const _DetailPage({required this.data});

  @override
  Widget build(BuildContext context) {
    final Color acc   = data['color'] as Color;
    final double rt   = data['rating'].toDouble();
    final List   vids = data['videos'] as List? ?? [];
    final bool   hf   = data['crowd'].toString().toLowerCase().contains('houseful') ||
                        data['crowd'].toString().toLowerCase().contains('packed');

    return Scaffold(
      backgroundColor: _kBg,
      body: CustomScrollView(slivers: [
        // ── Collapsing hero ────────────────────────────────────────────────
        SliverAppBar(
          pinned: true,
          expandedHeight: 260,
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.4),
                border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
              ),
              child: const Icon(Icons.arrow_back_ios_new,
                  color: Colors.white, size: 14),
            ),
            onPressed: () => Navigator.pop(context),
          ),
          flexibleSpace: FlexibleSpaceBar(
            background: _DetailHero(data: data, acc: acc, hf: hf),
          ),
        ),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
              // ── Chips row ────────────────────────────────────────────────
              Wrap(spacing: 10, runSpacing: 10, children: [
                _Chip(Icons.star_rounded,
                    '${rt.toStringAsFixed(1)} / 5.0', _kAmber),
                _Chip(Icons.people_rounded, data['crowd'], _kSky),
                if (vids.isNotEmpty)
                  _Chip(Icons.videocam_rounded,
                      '${vids.length} Clips', _kRose),
                if (hf)
                  _Chip(Icons.local_fire_department_rounded,
                      'Housefull', _kRose),
              ]),
              const SizedBox(height: 22),

              // ── Star row ─────────────────────────────────────────────────
              Row(children: List.generate(5, (i) => Padding(
                padding: const EdgeInsets.only(right: 3),
                child: Icon(
                  i < rt.round()
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: i < rt.round() ? _kAmber : Colors.white12,
                  size: 22),
              ))),
              const SizedBox(height: 18),

              // ── Full response quote ───────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: acc.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: acc.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('"',
                      style: GoogleFonts.outfit(
                          color: acc, fontSize: 44,
                          fontWeight: FontWeight.w900, height: 0.7)),
                  const SizedBox(height: 10),
                  Text(data['response'],
                      style: GoogleFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 15, height: 1.6)),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text('"',
                        style: GoogleFonts.outfit(
                            color: acc, fontSize: 44,
                            fontWeight: FontWeight.w900, height: 0.7)),
                  ),
                ],
              )),

              // ── Location row ──────────────────────────────────────────────
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Row(children: [
                  Icon(Icons.location_on_rounded, color: acc, size: 16),
                  const SizedBox(width: 10),
                  Expanded(child: Text(
                    '${data['city']}  ·  ${data['theatre']}',
                    style: GoogleFonts.outfit(color: Colors.white70, fontSize: 13),
                  )),
                  Text(data['time'],
                      style: GoogleFonts.outfit(
                          color: Colors.white30, fontSize: 11)),
                ]),
              ),

              if (vids.isNotEmpty) ...[
                const SizedBox(height: 28),
                // Section header
                Row(children: [
                  Container(
                    width: 4, height: 20,
                    decoration: BoxDecoration(
                      color: acc,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('REACTION CLIPS',
                      style: GoogleFonts.outfit(
                          color: Colors.white, fontSize: 14,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5)),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: acc.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('${vids.length}',
                        style: GoogleFonts.outfit(
                            color: acc, fontSize: 11,
                            fontWeight: FontWeight.w800)),
                  ),
                ]),
                const SizedBox(height: 14),
              ],
            ]),
          ),
        ),

        if (vids.isNotEmpty)
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (_, i) => _VideoTile(video: vids[i], acc: acc),
              childCount: vids.length,
            ),
          ),

        const SliverToBoxAdapter(child: SizedBox(height: 60)),
      ]),
    );
  }
}

class _DetailHero extends StatelessWidget {
  final Map<String, dynamic> data;
  final Color acc;
  final bool hf;
  const _DetailHero({required this.data, required this.acc, required this.hf});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [acc.withValues(alpha: 0.7), _kBg],
        ),
      ),
      child: Stack(fit: StackFit.expand, children: [
        // Decorative pattern
        Opacity(
          opacity: 0.04,
          child: CustomPaint(painter: _GridPainter()),
        ),
        // Emoji
        Positioned(
          right: 16, top: 50,
          child: Text(data['emoji'],
              style: const TextStyle(fontSize: 110)),
        ),
        // Bottom gradient
        Positioned.fill(child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.transparent, _kBg.withValues(alpha: 0.9)],
              stops: const [0.4, 1.0],
            ),
          ),
        )),
        // Info
        Positioned(
          left: 20, bottom: 24, right: 140,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min, children: [
            if (hf)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _kRose.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _kRose.withValues(alpha: 0.5)),
                ),
                child: Text('🔥 HOUSEFULL',
                    style: GoogleFonts.outfit(
                        color: _kRose, fontSize: 10,
                        fontWeight: FontWeight.w900)),
              ),
            Text(data['movie'],
                style: GoogleFonts.outfit(
                    color: Colors.white, fontSize: 26,
                    fontWeight: FontWeight.w900, height: 1.15),
                maxLines: 2),
            const SizedBox(height: 6),
            Row(children: [
              Icon(Icons.theaters_rounded, color: acc, size: 13),
              const SizedBox(width: 5),
              Expanded(child: Text(data['theatre'],
                  style: GoogleFonts.outfit(
                      color: acc, fontSize: 12,
                      fontWeight: FontWeight.w700),
                  maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CHIP
// ─────────────────────────────────────────────────────────────────────────────
class _Chip extends StatelessWidget {
  final IconData icon;
  final String   label;
  final Color    color;
  const _Chip(this.icon, this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: color, size: 14),
      const SizedBox(width: 5),
      Text(label,
          style: GoogleFonts.outfit(
              color: Colors.white, fontSize: 12,
              fontWeight: FontWeight.w700)),
    ]),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// VIDEO TILE
// ─────────────────────────────────────────────────────────────────────────────
class _VideoTile extends StatelessWidget {
  final Map  video;
  final Color acc;
  const _VideoTile({required this.video, required this.acc});

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _open(video['url'] ?? ''),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        decoration: BoxDecoration(
          color: _kCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _kBorder),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(children: [
            Stack(children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: CachedNetworkImage(
                  imageUrl: video['thumbnail'] ?? '',
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    color: Colors.white.withValues(alpha: 0.04),
                    child: Center(child: Icon(Icons.movie_rounded,
                        color: acc.withValues(alpha: 0.4), size: 44)),
                  ),
                ),
              ),
              // Overlay gradient
              Positioned.fill(child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.5)],
                  ),
                ),
              )),
              // Play button
              Positioned.fill(child: Center(
                child: Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: acc.withValues(alpha: 0.9),
                    boxShadow: [BoxShadow(color: acc.withValues(alpha: 0.5), blurRadius: 20)],
                  ),
                  child: const Icon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 30),
                ),
              )),
              if (video['duration'] != null)
                Positioned(
                  bottom: 8, right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(video['duration'],
                        style: GoogleFonts.outfit(
                            color: Colors.white, fontSize: 10,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(children: [
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(video['title'] ?? '',
                      style: GoogleFonts.outfit(
                          color: Colors.white, fontSize: 13,
                          fontWeight: FontWeight.bold),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(video['views'] ?? '',
                      style: GoogleFonts.outfit(
                          color: Colors.white38, fontSize: 11)),
                ])),
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: acc.withValues(alpha: 0.12),
                  ),
                  child: Icon(Icons.open_in_new_rounded, color: acc, size: 15),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CUSTOM PAINTERS
// ─────────────────────────────────────────────────────────────────────────────

class _NebulaPainter extends CustomPainter {
  final double t;
  const _NebulaPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    _blob(canvas, size,
      Offset(size.width * (0.1 + 0.12 * math.sin(t * math.pi * 2)),
             size.height * (0.15 + 0.1 * math.cos(t * math.pi * 2))),
      200, _kViolet.withValues(alpha: 0.1));
    _blob(canvas, size,
      Offset(size.width * (0.85 + 0.06 * math.cos(t * math.pi * 2)),
             size.height * (0.2  + 0.08 * math.sin(t * math.pi * 2))),
      160, _kRose.withValues(alpha: 0.07));
    _blob(canvas, size,
      Offset(size.width * (0.5  + 0.1 * math.sin(t * math.pi * 2 + 1)),
             size.height * (0.75 + 0.07 * math.cos(t * math.pi * 2 + 1))),
      180, _kSky.withValues(alpha: 0.07));
  }

  void _blob(Canvas c, Size s, Offset o, double r, Color col) {
    c.drawCircle(o, r,
      Paint()..shader = RadialGradient(colors: [col, Colors.transparent])
          .createShader(Rect.fromCircle(center: o, radius: r)));
  }

  @override
  bool shouldRepaint(_NebulaPainter old) => old.t != t;
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white..strokeWidth = 0.5;
    const step = 30.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }
  @override
  bool shouldRepaint(_) => false;
}
