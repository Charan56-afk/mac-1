import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'booking_models.dart';

// ── Design tokens ──────────────────────────────────────────────────────────────
class _TK {
  static const Color _bg = Color(0xFF050510);
  static const Color _card = Color(0xFF0F0F22);
  static const Color _cyan = Color(0xFF00F0FF);
  static const Color _pink = Color(0xFFFF0055);
  static const Color _violet = Color(0xFF8B5CF6);
  static const Color _amber = Color(0xFFF59E0B);
  static const Color _green = Color(0xFF10B981);
  static const Color _red = Color(0xFFEF4444);
  static const Color _blue = Color(0xFF3B82F6);
}

// ── Main workflow screen: 3D ticket booking platform ───────────────────────────
class TicketWorkflowScreen extends StatefulWidget {
  final List<Map<String, dynamic>> movies;
  final List<Theatre> theatres;
  final String? initialMovieId;
  final String? initialTheatreId;

  const TicketWorkflowScreen({
    super.key,
    this.movies = const [],
    this.theatres = const [],
    this.initialMovieId,
    this.initialTheatreId,
  });

  @override
  State<TicketWorkflowScreen> createState() => _TicketWorkflowScreenState();
}

class _TicketWorkflowScreenState extends State<TicketWorkflowScreen> {
  String _selectedPhase = 'collect';
  final _formKey = GlobalKey<FormState>();
  final _movieController = TextEditingController(text: 'Enter movie...');
  final _theatreController = TextEditingController(text: 'Select theatre...');
  final _dateController = TextEditingController(text: 'Select date');
  final _codeController = TextEditingController();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _selectedMovie;
  int _selectedCount = 0;
  int _currentStep = 1;

  // Phase 01 – reference cards (from slide deck)
  final List<Map<String, String>> _referenceCards = [
    {'emoji': '🎬', 'label': 'Visual Reference', 'desc': '5-6 strong visual references for the film look'},
    {'emoji': '📷', 'label': 'Photo Moodboard', 'desc': 'Lighting, color grade and composition anchors'},
    {'emoji': '🎨', 'label': 'Color Palette', 'desc': 'Dominant hues used across hero and background scenes'},
    {'emoji': '🎵', 'label': 'Audio Mood', 'desc': 'Score, SFX and ambient layers per sequence'},
    {'emoji': '🏙️', 'label': 'Location Sheets', 'desc': 'Exterior sets, streets and interiors to match'},
    {'emoji': '👗', 'label': 'Costume Frames', 'desc': 'Key costumes, makeup and 분장 moments'},
  ];

  // Phase 02 – stack selection
  final List<Map<String, dynamic>> _stackCards = [
    {
      'title': 'Frontend & Motion',
      'items': [
        {'icon': '⚡', 'label': 'Next.js', 'desc': 'React framework — routing, rendering and deployment'},
        {'icon': '🧩', 'label': 'React', 'desc': 'Component model for UI and canvas layers'},
        {'icon': '📜', 'label': 'Lenis', 'desc': 'Smooth-scroll, weighted motion'},
        {'icon': '🔷', 'label': 'GSAP', 'desc': 'Timeline animation engine'},
      ],
    },
    {
      'title': 'AI Content & 3D Gen',
      'items': [
        {'icon': '🔥', 'label': 'Higgsfield', 'desc': 'AI image/video hero visuals'},
        {'icon': '🦴', 'label': 'Tripo AI', 'desc': 'Turn reference into 3D mesh'},
        {'icon': '🥧', 'label': 'Blender', 'desc': 'Retopologize and export web-ready GLB'},
        {'icon': '✂️', 'label': 'EZGIF / Draco', 'desc': 'Video compression and mesh optimization'},
      ],
    },
  ];

  // Phase 04 – build rounds
  final List<Map<String, dynamic>> _buildRounds = [
    {
      'title': 'Round 1 – Structure',
      'items': [
        'Layout and page sections',
        'Spacing and grid',
        'Typography hierarchy',
        'No animation yet — build the skeleton first',
      ],
    },
    {
      'title': 'Round 2 – Motion',
      'items': [
        'Hero video or Three.js canvas',
        'Scroll effects with GSAP + Lenis',
        'Section transitions',
        'Keep animations subtle',
      ],
    },
    {
      'title': 'Round 3 – Polish',
      'items': [
        'Buttons and spacing',
        'Colors and contrast',
        'Hover states',
        'Micro-interactions',
      ],
    },
  ];

  // Phase 06 – backend selection
  final List<Map<String, dynamic>> _backendCards = [
    {
      'title': 'Neon',
      'tag': 'Serverless Postgres',
      'desc': 'A real Postgres database that spins up per branch or preview deploy. Pairs naturally with Next.js API routes or edge functions for forms, waitlists and simple content.',
    },
    {
      'title': 'Supabase',
      'tag': 'SaaS',
      'desc': 'Postgres, auth, storage and realtime in one. The fastest path to client dashboards, e-commerce accounts, or anything that needs login and file uploads out of the box.',
    },
    {
      'title': 'Spring Boot',
      'tag': 'Custom service',
      'desc': 'A dedicated Java backend for projects with real business logic — enterprise clients, internal tools, or anything a serverless function can\'t comfortably hold.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  void _loadInitialData() {
    if (widget.movies.isNotEmpty) {
      _selectedMovie = widget.movies.first;
      _movieController.text = widget.movies.first['title'] ?? '';
    }
    if (widget.theatres.isNotEmpty) {
      _theatreController.text = widget.theatres.first.name;
    }
  }

  @override
  void dispose() {
    _movieController.dispose();
    _theatreController.dispose();
    _dateController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  // ── Phase navigation ────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _TK._bg,
      appBar: AppBar(
        backgroundColor: _TK._bg,
        elevation: 0,
        title: Text(
          'Booking Workflow',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            if (_currentStep > 1) {
              _prevPhase();
            } else {
              Navigator.of(context).maybePop();
            }
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            tooltip: 'Reset',
            onPressed: _resetWorkflow,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: _buildCurrentPhase(),
        ),
      ),
    );
  }

  void _nextPhase() {
    if (_currentStep < 4) {
      setState(() => _currentStep += 1);
      _selectedPhase = _currentStep.toString();
    }
  }

  void _prevPhase() {
    if (_currentStep > 1) {
      setState(() => _currentStep -= 1);
      _selectedPhase = _currentStep.toString();
    }
  }

  void _resetWorkflow() {
    setState(() {
      _currentStep = 1;
      _selectedPhase = 'collect';
      _error = null;
      _selectedCount = 0;
    });
    _codeController.clear();
  }

  // ── Form validation ─────────────────────────────────────────────────────────
  String? _validateMovie(String? v) {
    if (v == null || v.trim().isEmpty) return 'Pick a movie first';
    if (v.toLowerCase().contains('enter')) return 'Please select a real movie from the list';
    return null;
  }

  String? _validateCode(String? v) {
    if (v == null || v.trim().isEmpty) return 'Enter your ticket code';
    if (v.trim().length < 6) return 'Ticket codes are 6 characters';
    if (!RegExp(r'^[A-Z0-9]{6,8}$').hasMatch(v.trim())) {
      return 'Use letters and numbers only';
    }
    return null;
  }

  // ── 3D Preview (Three.js placeholder) ──────────────────────────────────────
  Widget _build3DPreview() {
    return Container(
      width: double.infinity,
      height: 320,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: _TK._card,
        border: Border.all(color: _TK._cyan.withValues(alpha: 0.15), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _TK._cyan.withValues(alpha: 0.08),
            blurRadius: 40,
            spreadRadius: -6,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Rotating globe placeholder
          Center(
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(50),
                boxShadow: [
                  BoxShadow(
                    color: _TK._cyan.withValues(alpha: 0.12),
                    blurRadius: 40,
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.abc, size: 44, color: _TK._cyan),
                  const SizedBox(height: 8),
                  Text(
                    '3D SPACE',
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      color: Colors.white54,
                      letterSpacing: 3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Floating ticket cards
          Positioned(
            right: 60,
            bottom: 40,
            child: _ticketCard('LIVE', 'Pushpa 2', _TK._pink),
          ),
          Positioned(
            left: 60,
            bottom: 40,
            child: _ticketCard('LIVE', 'Kalki 2898', _TK._amber),
          ),
          Positioned(
            right: 60,
            top: 60,
            child: _ticketCard('PREMIERE', 'Balakrishna', _TK._green),
          ),
          Positioned(
            left: 60,
            top: 60,
            child: _ticketCard('WORLD', 'First Look', _TK._violet),
          ),
          // Center overlay label
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black54],
                  stops: [0.0, 0.7],
                ),
              ),
              child: Center(
                child: Text(
                  '3D Prototype\nLive Preview',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.white70,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ticketCard(String label, String title, Color accent) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.black.withValues(alpha: 0.45),
        border: Border.all(color: accent.withValues(alpha: 0.3), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 8,
              color: accent,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 14,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ── Render each phase ───────────────────────────────────────────────────────
  Widget _buildCurrentPhase() {
    switch (_selectedPhase) {
      case 'collect':
        return _buildPhase01();
      case 'stack':
        return _buildPhase02();
      case 'generate':
        return _buildPhase03();
      case 'build':
        return _buildPhase04();
      case 'components':
        return _buildPhase05();
      case 'backend':
        return _buildPhase06();
      case 'ship':
        return _buildPhase07();
      case 'preview':
        return _buildSeatSelection();
      case 'book':
        return _buildPhase08();
      default:
        return _buildPhase01();
    }
  }

  // ── Phase 01: Collect references ───────────────────────────────────────────
  Widget _buildPhase01() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_TK._cyan, _TK._pink],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.photo_library_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Phase 01 — Collect references',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Gather 5–6 strong visual references before touching any AI tool. This prevents generic-looking output later.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.6,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          // Reference cards grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 1.4,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
            ),
            itemCount: _referenceCards.length,
            itemBuilder: (context, idx) {
              final card = _referenceCards[idx];
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white.withValues(alpha: 0.04),
                  border: Border.all(
                    color: _TK._cyan.withValues(alpha: 0.15),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: _TK._cyan.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _TK._cyan.withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          card['emoji']!,
                          style: GoogleFonts.outfit(
                            fontSize: 26,
                            color: _TK._cyan,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      card['label']!,
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      card['desc']!,
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        height: 1.4,
                        color: Colors.white70,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          // Style anchor callout
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _TK._amber.withValues(alpha: 0.25), width: 1),
              color: _TK._amber.withValues(alpha: 0.05),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _TK._amber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.style_rounded, color: _TK._amber),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: GoogleFonts.outfit(fontSize: 13, color: Colors.white),
                      children: [
                        const TextSpan(
                          text: 'Style anchor: ',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const TextSpan(
                          text: '"modern dark AI startup with cinematic motion"',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Quote
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _TK._cyan.withValues(alpha: 0.15), width: 1),
            ),
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (b) => const LinearGradient(
                colors: [_TK._cyan, _TK._pink, _TK._amber],
              ).createShader(b),
              child: Text(
                '“Good visuals come from good references. If phase 01 was weak, every AI output here will be weak too.”',
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Continue button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _selectedMovie != null
                  ? _nextPhase
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _selectedMovie != null
                    ? _TK._cyan
                    : Colors.grey,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                disabledBackgroundColor: Colors.grey,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _selectedMovie != null ? Icons.arrow_forward_rounded : Icons.lock,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _selectedMovie != null
                        ? 'Continue to Stack'
                        : 'Select a movie first',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Phase 02: Assemble stack ───────────────────────────────────────────────
  Widget _buildPhase02() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_TK._violet, _TK._amber],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.build_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Phase 02 — Assemble your stack',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Set everything up once. Four layers: what you plan with, what you build the interface in, what generates content, and what stores data.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.6,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          // Stack cards
          ..._stackCards.map((layer) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: _TK._cyan.withValues(alpha: 0.08),
                    border: Border.all(
                      color: _TK._cyan.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _TK._cyan.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.layers_rounded, color: _TK._cyan),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        layer['title'] ?? '',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                ...layer['items'].asMap().entries.map((e) {
                  final item = e.value;
                  return Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Text(
                          item['icon'] ?? '',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            color: _TK._cyan,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          item['label'] ?? '',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item['desc'] ?? '',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              height: 1.3,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            );
          }),
          const SizedBox(height: 20),
          // Select movie form
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _TK._cyan.withValues(alpha: 0.15), width: 1),
              color: Colors.white.withValues(alpha: 0.04),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _movieController,
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        color: Colors.white,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Enter movie name',
                        hintStyle: GoogleFonts.outfit(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                        prefixIcon: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _TK._cyan.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.movie_outlined,
                            color: _TK._cyan,
                          ),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                      validator: _validateMovie,
                      onChanged: (v) {
                        if (v.toLowerCase().contains('pushpa')) {
                          _selectedMovie = {
                            'title': 'Pushpa 2: The Rule',
                            'poster': 'assets/pushpa_poster.png',
                            'id': 'movie_002',
                          };
                          setState(() {});
                        } else if (v.toLowerCase().contains('kalki')) {
                          _selectedMovie = {
                            'title': 'Kalki 2898 AD',
                            'poster': 'assets/kalki_poster.png',
                            'id': 'movie_001',
                          };
                          setState(() {});
                        } else if (v.toLowerCase().contains('balakrishna')) {
                          _selectedMovie = {
                            'title': 'Balakrishna: The Legend',
                            'poster': 'assets/balakrishna_poster.png',
                            'id': 'movie_003',
                          };
                          setState(() {});
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Continue
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _selectedMovie != null && _selectedCount > 0
                  ? _nextPhase
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _TK._cyan,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.arrow_forward_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'Continue to Generate',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Phase 03: Generate visuals & 3D assets ─────────────────────────────────
  Widget _buildPhase03() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_TK._green, _TK._amber],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Phase 03 — Generate visuals + 3D assets',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Feed a reference image or prompt into Tripo AI to get a first 3D model. Bring it into Blender to clean the mesh, retopologize and export as web-ready glTF/GLB before it touches Three.js.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.6,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          // Generation pill chips
          Wrap(
            spacing: 10,
            children: [
              _pillChip('Reference image', Icons.image_rounded),
              _pillChip('Prompt', Icons.edit_note_rounded),
              _pillChip('First mesh', Icons.crop_original_rounded),
              _pillChip('Lighting', Icons.ac_unit_rounded),
              _pillChip('Mood', Icons.sentiment_satisfied_rounded),
              _pillChip('Colors', Icons.color_lens_rounded),
              _pillChip('Camera angle', Icons.camera_alt_rounded),
              _pillChip('Environment', Icons.location_city_rounded),
              _pillChip('Style', Icons.style_rounded),
            ],
          ),
          const SizedBox(height: 20),
          // 3D preview
          _build3DPreview(),
          const SizedBox(height: 20),
          // Generate button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _currentStep < 4 ? _nextPhase : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _TK._green,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.arrow_forward_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'Generate Assets',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Phase 04: Build the website ────────────────────────────────────────────
  Widget _buildPhase04() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_TK._pink, _TK._cyan],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.code_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Phase 04 — Build the website',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Don\'t ask AI to build the entire site in one prompt. Build in three rounds, in Next.js and React. Add complexity only after the layer below it is solid.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.6,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          // Rounds
          ..._buildRounds.map((round) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: _TK._cyan.withValues(alpha: 0.05),
                    border: Border.all(
                      color: _TK._cyan.withValues(alpha: 0.15),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _TK._cyan.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.layers_rounded, color: _TK._cyan),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        round['title'] ?? '',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                ...round['items'].asMap().entries.map((e) {
                  final i = e.key;
                  final item = e.value;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: _TK._cyan.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Center(
                            child: Text(
                              '${i + 1}',
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: _TK._cyan,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              height: 1.4,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            );
          }),
          const SizedBox(height: 20),
          // Continue
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _currentStep < 4 ? _nextPhase : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _TK._pink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.arrow_forward_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'Continue to Components',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Phase 05: Premium components ───────────────────────────────────────────
  Widget _buildPhase05() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_TK._amber, _TK._violet],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.category_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Phase 05 — Add premium components',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Some sections are already solved perfectly. Don\'t rebuild contact forms, pricing tables, marquees, testimonials or footers from scratch — import and restyle.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.6,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          // 21st.dev & Magic UI cards
          Row(
            children: [
              _componentCard(
                '21st.dev',
                'Premium, modern React components built for exactly this kind of restyle-and-ship workflow.',
                _TK._violet,
              ),
              const SizedBox(width: 16),
              _componentCard(
                'Magic UI',
                'Animated components and visual effects that pair well with a GSAP + Lenis motion layer.',
                _TK._amber,
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Callout
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _TK._cyan.withValues(alpha: 0.2), width: 1),
              color: _TK._cyan.withValues(alpha: 0.03),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _TK._cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.layers_rounded, color: _TK._cyan),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '2–3 strong premium components is enough. Too many styles at once makes a site feel inconsistent.',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Continue
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _currentStep < 4 ? _nextPhase : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _TK._amber,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.arrow_forward_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'Continue to Backend',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Phase 06: Backend ──────────────────────────────────────────────────────
  Widget _buildPhase06() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_TK._green, _TK._blue],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.dns_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Phase 06 — Wire up the backend',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Even a premium marketing site usually needs somewhere for data to live — a contact form, a waitlist, gated content, or client accounts. Add only as much backend as the project actually needs.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.6,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          // Backend cards
          ..._backendCards.map((card) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Card(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _TK._green.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _TK._green.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.check_circle_rounded, color: _TK._green),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              card['title'] ?? '',
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          card['desc'] ?? '',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            height: 1.5,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 20),
          // Select backend selector
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _TK._cyan.withValues(alpha: 0.15), width: 1),
                    color: Colors.white.withValues(alpha: 0.04),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select backend',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: Colors.white70,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButton<String>(
                        value: _selectedPhase,
                        hint: Text(
                          'None selected',
                          style: GoogleFonts.outfit(fontSize: 13, color: Colors.white70),
                        ),
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          color: Colors.white,
                        ),
                        underline: const SizedBox(),
                        items: ['Select backend', 'Neon', 'Supabase', 'Spring Boot'].map((label) {
                          return DropdownMenuItem(
                            value: label,
                            child: Text(
                              label,
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: Colors.white,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (v) {
                          setState(() => _selectedPhase = v ?? 'collect');
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Continue
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _currentStep < 4 ? _nextPhase : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _TK._green,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.arrow_forward_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'Continue to Ship',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Phase 07: Ship & glossary ──────────────────────────────────────────────
  Widget _buildPhase07() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_TK._cyan, _TK._pink],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.cloud_upload_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Phase 07 — Ship & glossary',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'The gap between beginner and premium websites is rarely coding skill. It\'s visual direction, consistency, spacing, motion, and typography — held together with restraint. The best sites are usually the simplest ones. Practice on real projects; that\'s how your eye improves.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.6,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          // Glossary cards
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 1.5,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: _glossaryItems.length,
            itemBuilder: (context, idx) {
              final item = _glossaryItems[idx];
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white.withValues(alpha: 0.04),
                  border: Border.all(
                    color: _TK._cyan.withValues(alpha: 0.12),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      (item['icon'] as IconData?) ?? Icons.info_rounded,
                      size: 20,
                      color: _TK._cyan,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item['term'] ?? '',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      item['def'] ?? '',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        height: 1.3,
                        color: Colors.white70,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          // Callout
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _TK._amber.withValues(alpha: 0.25), width: 1),
              color: _TK._amber.withValues(alpha: 0.05),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _TK._amber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.info_rounded, color: _TK._amber),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Build consistently. That’s how premium work happens.',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Contact card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _TK._cyan.withValues(alpha: 0.2), width: 1),
              color: _TK._cyan.withValues(alpha: 0.02),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _TK._cyan.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.email_rounded, color: _TK._cyan),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Need help building yours?',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'If you\'re still stuck, or want a premium website designed professionally, I can help — using this exact workflow.',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    height: 1.4,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _TK._cyan.withValues(alpha: 0.3), width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.admin_panel_settings_rounded, size: 14, color: _TK._cyan),
                      const SizedBox(width: 6),
                      Text(
                        'karthikakashsv@gmail.com',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: _TK._cyan,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _TK._pink.withValues(alpha: 0.3), width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.business_rounded, size: 14, color: _TK._pink),
                      const SizedBox(width: 6),
                      Text(
                        '@genz.webdeveloper',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: _TK._pink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Build consistent callout
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _TK._amber.withValues(alpha: 0.3), width: 1),
              color: _TK._amber.withValues(alpha: 0.05),
            ),
            child: Row(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: _TK._amber.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Center(
                    child: Text(
                      '│',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        color: _TK._amber,
                        height: 1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Build consistently. That\'s how premium work happens.',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Phase 08: Final ticket booking ─────────────────────────────────────────
  Widget _buildPhase08() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_TK._pink, _TK._cyan],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.confirmation_number_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Book your tickets',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Enter your ticket code to access your booking. We\'ll take you to the 3D seat selection and check-in.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.6,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          Form(
            key: _formKey,
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _TK._cyan.withValues(alpha: 0.15), width: 1),
                    color: Colors.white.withValues(alpha: 0.04),
                  ),
                  child: TextFormField(
                    controller: _codeController,
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      color: Colors.white,
                      letterSpacing: 4,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Enter your ticket code (e.g. ABC123)',
                      hintStyle: GoogleFonts.outfit(
                        fontSize: 13,
                        color: Colors.white70,
                      ),
                      prefixIcon: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _TK._cyan.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.verified_user_rounded,
                          color: _TK._cyan,
                        ),
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                    ),
                    validator: _validateCode,
                  ),
                ),
                const SizedBox(height: 20),
                // Book button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _formKey.currentState?.validate() == true
                        ? () {
                            setState(() {
                              _loading = true;
                              _error = null;
                            });
                            // Simulate booking process
                            Future.delayed(const Duration(seconds: 2), () {
                              if (mounted) {
                                setState(() {
                                  _loading = false;
                                  _currentStep = 4;
                                  _selectedPhase = 'preview';
                                });
                              }
                            });
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _TK._pink,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      disabledBackgroundColor: Colors.grey,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_loading)
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        else
                          const Icon(Icons.confirmation_number_rounded, color: Colors.white),
                        const SizedBox(width: 8),
                        Text(
                          _loading ? 'Processing...' : 'Book Now',
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _TK._red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _TK._red.withValues(alpha: 0.3), width: 1),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded, color: _TK._red),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: _TK._red,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 3D Seat Selection (placeholder) ────────────────────────────────────────
  Widget _buildSeatSelection() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_TK._blue, _TK._green],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.dvr_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  '3D Seat Selection',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Interact with the 3D seat map below. Click to select or deselect seats. Premium seats are highlighted in amber.',
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.6,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          // Simulated 3D seat map
          Container(
            width: double.infinity,
            height: 320,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: _TK._card,
              border: Border.all(color: _TK._cyan.withValues(alpha: 0.15), width: 1.5),
            ),
            child: Stack(
              children: [
                // Iterable seats
                ...List.generate(12, (row) {
                  final isPremium = row % 3 == 0;
                  return Visibility(
                    visible: row < 8,
                    child: Positioned(
                      top: 40 + (row * 32),
                      left: 30,
                      right: 30,
                      child: Column(
                        children: List.generate(6, (col) {
                          final isSelected = _selectedCount > 0 && _selectedCount <= 6;
                          final seatColor = isPremium
                              ? _TK._amber
                              : _TK._blue.withValues(alpha: 0.3);

                          return GestureDetector(
                            onTap: isSelected ? null : () {
                              setState(() {
                                _selectedCount += 1;
                              });
                            },
                            child: Container(
                              width: 42,
                              height: 42,
                              margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? seatColor
                                    : seatColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? seatColor
                                      : seatColor.withValues(alpha: 0.25),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: seatColor.withValues(alpha: 0.15),
                                    blurRadius: 8,
                                    spreadRadius: 0,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  isSelected ? '✓' : (col + 1).toString(),
                                  style: GoogleFonts.outfit(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.white54,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  );
                }),
                // Row labels
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(12, (_) {
                      return Container(
                        width: 42,
                        height: 24,
                        decoration: BoxDecoration(
                          color: _TK._card,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: _TK._cyan.withValues(alpha: 0.1), width: 1),
                        ),
                        child: Center(
                          child: Text(
                            'A${_selectedCount > 0 && _selectedCount <= 6 ? '✓' : ''}',
                            style: GoogleFonts.outfit(
                              fontSize: 8,
                              color: Colors.white54,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                // Legend
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _legendDot(_TK._amber, 'Premium'),
                      const SizedBox(height: 4),
                      _legendDot(_TK._blue, 'Standard'),
                      const SizedBox(height: 4),
                      _legendDot(_TK._green, 'Available'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Selected seats count
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: _TK._cyan.withValues(alpha: 0.05),
              border: Border.all(color: _TK._cyan.withValues(alpha: 0.1), width: 1),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: _TK._cyan),
                const SizedBox(width: 8),
                Text(
                  '$_selectedCount seat${_selectedCount != 1 ? 's' : ''} selected',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Confirm seat button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _selectedCount > 0 ? () {
                setState(() {
                  _currentStep = 4;
                  _selectedPhase = 'preview';
                });
              } : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _TK._cyan,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'Confirm Seats',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 10,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  // ── Reusable widgets ───────────────────────────────────────────────────────
  Widget _pillChip(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _TK._cyan.withValues(alpha: 0.1), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _TK._cyan),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 10,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }

  Widget _componentCard(String title, String desc, Color accent) {
    return Container(
      width: 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withValues(alpha: 0.04),
        border: Border.all(color: accent.withValues(alpha: 0.2), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                title[0].toUpperCase(),
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            desc,
            style: GoogleFonts.outfit(
              fontSize: 11,
              height: 1.4,
              color: Colors.white70,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  List<Map<String, String>> get _glossaryItems => [
    {'term': 'Hero section', 'def': 'The main top section visitors see first.', 'icon': '🏆'},
    {'term': 'Prompt', 'def': 'Instructions you give to AI.', 'icon': '📝'},
    {'term': 'Component', 'def': 'A reusable section, like a form or pricing table.', 'icon': '🧩'},
    {'term': 'Motion library', 'def': 'A tool used to create animations — GSAP, Motion.dev, Lenis.', 'icon': '🎬'},
    {'term': 'glTF / GLB', 'def': 'The standard file format for web-ready 3D models exported from Blender.', 'icon': '🌐'},
    {'term': 'BaaS', 'def': 'Backend-as-a-service — database, auth and storage bundled, like Supabase.', 'icon': '☁️'},
    {'term': 'Responsive design', 'def': 'A website that looks right on phones, tablets and desktops.', 'icon': '📱'},
    {'term': 'Edge function', 'def': 'A small piece of backend code that runs close to the visitor, not in one central server.', 'icon': '⚡'},
  ];
}
