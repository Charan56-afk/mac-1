import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';

import 'package:flutter_application_1/core/constants.dart';

import 'package:flutter_application_1/features/movies/hero_movie_info_screen.dart';
import 'package:flutter_application_1/features/movies/movie_details_screen.dart';
import 'package:flutter_application_1/features/social/buzz_details_screen.dart';
import 'package:flutter_application_1/features/social/add_review_screen.dart';
import 'package:flutter_application_1/features/profile/profile_screen.dart';
import 'package:flutter_application_1/core/utils.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  CINEMA SEARCH SCREEN  — Premium glassmorphic discover experience
// ─────────────────────────────────────────────────────────────────────────────
class CinemaSearchScreen extends StatefulWidget {
  final String initialQuery;
  const CinemaSearchScreen({super.key, this.initialQuery = ''});

  @override
  State<CinemaSearchScreen> createState() => _CinemaSearchScreenState();
}

class _CinemaSearchScreenState extends State<CinemaSearchScreen>
    with TickerProviderStateMixin {
  // ── Controllers ──
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  late AnimationController _pulseCtrl;
  late AnimationController _shimmerCtrl;
  late Animation<double> _pulseAnim;
  late Animation<double> _shimmerAnim;

  // ── State ──
  String _searchQuery = '';
  String _activeCategory = 'ALL';
  List<String> _recentSearches = [];
  Timer? _debounce;

  List<Map<String, dynamic>> _movies = [];
  List<Map<String, dynamic>> _buzz = [];
  List<Map<String, dynamic>> _reviews = [];
  List<Map<String, dynamic>> _people = [];

  bool _isLoading = true;
  bool _isPeopleLoading = false;

  // ── Category config ──
  static const List<_Cat> _categories = [
    _Cat('ALL',     Icons.apps_rounded,          Color(0xFF00F0FF)),
    _Cat('MOVIES',  Icons.movie_rounded,          Color(0xFFFF6B35)),
    _Cat('BUZZ',    Icons.bolt_rounded,           Color(0xFFFFD700)),
    _Cat('REVIEWS', Icons.rate_review_rounded,    Color(0xFFFF4785)),
    _Cat('PEOPLE',  Icons.person_search_rounded,  Color(0xFF7B2FFF)),
  ];

  final List<String> _trendingKeywords = [
    'Funky', 'The Raja Saab', 'Prabhas', 'Vishwak Sen',
    'Box Office', 'Seetha Payanam', 'Comedy', 'Trailer',
  ];

  @override
  void initState() {
    super.initState();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
    _shimmerAnim = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(parent: _shimmerCtrl, curve: Curves.easeInOut),
    );

    _loadRecentSearches();
    _fetchSearchData();
    _searchController.addListener(_onSearchChanged);
    _searchFocusNode.addListener(() => setState(() {}));

    if (widget.initialQuery.isNotEmpty) {
      _searchController.text = widget.initialQuery;
      _searchQuery = widget.initialQuery;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _shimmerCtrl.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged() {
    final q = _searchController.text;
    setState(() => _searchQuery = q);
    _debounce?.cancel();
    if (q.trim().length >= 2 &&
        (_activeCategory == 'ALL' || _activeCategory == 'PEOPLE')) {
      _debounce = Timer(const Duration(milliseconds: 400), () {
        _searchPeople(q.trim());
      });
    } else if (q.trim().isEmpty) {
      setState(() => _people = []);
    }
  }

  // ── Data Fetching ──────────────────────────────────────────────────────────
  Future<void> _fetchSearchData() async {
    setState(() => _isLoading = true);
    try {
      final responses = await Future.wait([
        http.get(Uri.parse(AppConstants.movies)).timeout(const Duration(seconds: 5)),
        http.get(Uri.parse(AppConstants.industryBuzz)).timeout(const Duration(seconds: 5)),
        http.get(Uri.parse(AppConstants.reviews)).timeout(const Duration(seconds: 5)),
      ]);
      if (mounted) {
        setState(() {
          if (responses[0].statusCode == 200) {
            _movies = List<Map<String, dynamic>>.from(json.decode(responses[0].body));
          } else {
            _movies = _getMockMovies();
          }
          if (responses[1].statusCode == 200) {
            _buzz = List<Map<String, dynamic>>.from(json.decode(responses[1].body));
          }
          if (responses[2].statusCode == 200) {
            _reviews = List<Map<String, dynamic>>.from(json.decode(responses[2].body));
          }
          _mergeMoviesFromReviews();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() { _movies = _getMockMovies(); _isLoading = false; });
    }
  }

  Future<void> _searchPeople(String query) async {
    if (query.isEmpty) { setState(() => _people = []); return; }
    setState(() => _isPeopleLoading = true);
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/users/search?q=${Uri.encodeComponent(query)}'))
          .timeout(const Duration(seconds: 5));
      if (mounted && response.statusCode == 200) {
        setState(() {
          _people = List<Map<String, dynamic>>.from(json.decode(response.body));
          _isPeopleLoading = false;
        });
      } else if (mounted) {
        setState(() => _isPeopleLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isPeopleLoading = false);
    }
  }

  void _mergeMoviesFromReviews() {
    final existing = _movies.map((m) => (m['title'] ?? '').toString().toLowerCase().trim()).toSet();
    for (final r in _reviews) {
      final title = (r['movieTitle'] ?? '').toString().trim();
      if (title.isNotEmpty && !existing.contains(title.toLowerCase())) {
        existing.add(title.toLowerCase());
        _movies.add({
          "id": r['id'] ?? r['_id'] ?? title,
          "title": title,
          "image": r['posterUrl'] ?? '',
          "desc": r['synopsis'] ?? r['comment'] ?? '',
          "tags": r['genre'] ?? 'General',
          "rating": (r['rating'] ?? 0.0).toString(),
          "releaseYear": r['releaseYear'] ?? '2024',
        });
      }
    }
  }

  List<Map<String, dynamic>> _getMockMovies() => [
    {"id":"1","title":"Funky","image":"https://m.media-amazon.com/images/M/MV5BY2NhMDM5MTktYjYwMS00OTMzLWFmZjgtYjNlMjdhMGQ2N2VmXkEyXkFqcGc@._V1_.jpg","desc":"Anudeep Kv and Vishwak Sen's Comedy Ride.","tags":"Comedy • Drama","rating":"8.1","releaseYear":"2024"},
    {"id":"2","title":"Couple Friendly","image":"https://cdn.district.in/movies-assets/images/cinema/Couple-Friendly_Poster-4b0a2a70-0586-11f1-ac1f-3391dbf045e5.jpg","desc":"A romantic comedy film.","tags":"Comedy • Romance","rating":"7.5","releaseYear":"2023"},
    {"id":"3","title":"Seetha Payanam","image":"https://cdn.district.in/movies-assets/images/cinema/Seetha-Payanam-gallery-c7477390-14ff-11f0-afe9-91710f201788.jpg","desc":"A romantic drama film.","tags":"Drama • Romance","rating":"8.3","releaseYear":"2024"},
    {"id":"5","title":"The Raja Saab","image":"https://m.media-amazon.com/images/M/MV5BOGUyODA1OGUtNDBlMy00NGY2LTk3ZmUtMDQ1MTM1ODU2NzQwXkEyXkFqcGc@._V1_.jpg","desc":"A horror-comedy featuring Prabhas.","tags":"Horror • Comedy • Action","rating":"8.9","releaseYear":"2025"},
  ];

  // ── Recent Searches ────────────────────────────────────────────────────────
  Future<void> _loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _recentSearches = prefs.getStringList('recent_searches') ?? []);
  }

  Future<void> _saveSearch(String q) async {
    if (q.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    _recentSearches.remove(q.trim());
    _recentSearches.insert(0, q.trim());
    if (_recentSearches.length > 8) _recentSearches = _recentSearches.sublist(0, 8);
    await prefs.setStringList('recent_searches', _recentSearches);
    if (mounted) setState(() {});
  }

  Future<void> _deleteSearch(String q) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _recentSearches.remove(q));
    await prefs.setStringList('recent_searches', _recentSearches);
  }

  Future<void> _clearAllSearches() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _recentSearches.clear());
    await prefs.setStringList('recent_searches', []);
  }

  // ── Filtered Results ───────────────────────────────────────────────────────
  List<Map<String, dynamic>> get _filteredMovies {
    if (_searchQuery.trim().isEmpty) return [];
    final q = _searchQuery.toLowerCase();
    return _movies.where((m) =>
      (m['title'] ?? '').toString().toLowerCase().contains(q) ||
      (m['tags']  ?? '').toString().toLowerCase().contains(q)
    ).toList();
  }

  List<Map<String, dynamic>> get _filteredBuzz {
    if (_searchQuery.trim().isEmpty) return [];
    final q = _searchQuery.toLowerCase();
    return _buzz.where((b) =>
      (b['title'] ?? '').toString().toLowerCase().contains(q) ||
      (b['desc'] ?? b['description'] ?? '').toString().toLowerCase().contains(q)
    ).toList();
  }

  List<Map<String, dynamic>> get _filteredReviews {
    if (_searchQuery.trim().isEmpty) return [];
    final q = _searchQuery.toLowerCase();
    return _reviews.where((r) =>
      (r['movieTitle'] ?? '').toString().toLowerCase().contains(q) ||
      (r['comment']   ?? '').toString().toLowerCase().contains(q) ||
      (r['genre']     ?? '').toString().toLowerCase().contains(q)
    ).toList();
  }

  _Cat get _activeCat => _categories.firstWhere((c) => c.id == _activeCategory);

  // ─────────────────────────────────────────────────────────────────────────
  //  BUILD
  // ─────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final movies  = _filteredMovies;
    final buzz    = _filteredBuzz;
    final reviews = _filteredReviews;
    final cat     = _activeCat;

    final hasMovies  = movies.isNotEmpty;
    final hasBuzz    = buzz.isNotEmpty;
    final hasReviews = reviews.isNotEmpty;
    final hasPeople  = _people.isNotEmpty;
    final hasResults = hasMovies || hasBuzz || hasReviews || hasPeople || _isPeopleLoading;

    return Scaffold(
      backgroundColor: const Color(0xFF08080F),
      body: Stack(
        children: [
          // ── Floating ambient orbs ──────────────────────────────────────
          AnimatedBuilder(
            animation: _pulseAnim,
            builder: (context, child) => Stack(children: [
              Positioned(
                top: -80, right: -60,
                child: _Orb(
                  size: 280,
                  color: cat.color.withValues(alpha: _pulseAnim.value * 0.12),
                  blur: 100,
                ),
              ),
              Positioned(
                bottom: -100, left: -80,
                child: _Orb(
                  size: 320,
                  color: const Color(0xFF7B2FFF).withValues(alpha: _pulseAnim.value * 0.08),
                  blur: 120,
                ),
              ),
            ]),
          ),

          SafeArea(
            child: Column(
              children: [
                // ── Header ──────────────────────────────────────────────
                _buildHeader(),

                // ── Search box ──────────────────────────────────────────
                _buildSearchBox(cat),

                // ── Category pills ──────────────────────────────────────
                _buildCategoryPills(),

                // ── Body ────────────────────────────────────────────────
                Expanded(
                  child: _isLoading
                      ? _buildShimmerLoading()
                      : _searchQuery.trim().isEmpty
                          ? _buildIdleState()
                          : !hasResults
                              ? _buildEmptyState()
                              : _buildResults(movies, buzz, reviews),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── HEADER ───────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        children: [
          // Back button
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 1),
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 16),
            ),
          ),
          const SizedBox(width: 14),

          // Gradient title
          ShaderMask(
            shaderCallback: (b) => const LinearGradient(
              colors: [Color(0xFF00F0FF), Color(0xFFBB88FF)],
            ).createShader(b),
            child: Text(
              'DISCOVER',
              style: GoogleFonts.outfit(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
                color: Colors.white,
              ),
            ),
          ),

          const Spacer(),

          // + Review button
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddReviewScreen()),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF4785), Color(0xFFFF6B35)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF4785).withValues(alpha: 0.35),
                    blurRadius: 12, offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.rate_review_rounded, color: Colors.white, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    '+ REVIEW',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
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

  // ─── SEARCH BOX ───────────────────────────────────────────────────────────
  Widget _buildSearchBox(_Cat cat) {
    final focused = _searchFocusNode.hasFocus;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 54,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: focused ? 0.10 : 0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: focused
                ? cat.color.withValues(alpha: 0.9)
                : Colors.white.withValues(alpha: 0.12),
            width: focused ? 1.5 : 1.0,
          ),
          boxShadow: focused
              ? [
                  BoxShadow(
                    color: cat.color.withValues(alpha: 0.25),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ]
              : [],
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            AnimatedBuilder(
              animation: _pulseAnim,
              builder: (context, child) => ShaderMask(
                shaderCallback: (b) => LinearGradient(
                  colors: [cat.color, const Color(0xFFBB88FF)],
                ).createShader(b),
                child: Icon(
                  Icons.search_rounded,
                  color: Colors.white,
                  size: focused ? 24 : 22,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                textInputAction: TextInputAction.search,
                onSubmitted: _saveSearch,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: _activeCategory == 'PEOPLE'
                      ? 'Search by name or @handle...'
                      : 'Movies, buzz, reviews, people...',
                  hintStyle: GoogleFonts.outfit(
                    color: Colors.white30,
                    fontSize: 15,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              GestureDetector(
                onTap: () {
                  _searchController.clear();
                  setState(() { _searchQuery = ''; _people = []; });
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                  child: const Icon(Icons.close_rounded, color: Colors.white60, size: 16),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ─── CATEGORY PILLS ───────────────────────────────────────────────────────
  Widget _buildCategoryPills() {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _categories.length,
        separatorBuilder: (context, i) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final cat = _categories[i];
          final active = _activeCategory == cat.id;
          return GestureDetector(
            onTap: () {
              setState(() => _activeCategory = cat.id);
              if ((cat.id == 'PEOPLE' || cat.id == 'ALL') &&
                  _searchQuery.trim().length >= 2) {
                _searchPeople(_searchQuery.trim());
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: active
                    ? LinearGradient(
                        colors: [
                          cat.color.withValues(alpha: 0.35),
                          cat.color.withValues(alpha: 0.15),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: active ? null : Colors.white.withValues(alpha: 0.06),
                border: Border.all(
                  color: active
                      ? cat.color.withValues(alpha: 0.9)
                      : Colors.white.withValues(alpha: 0.10),
                  width: active ? 1.5 : 1.0,
                ),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: cat.color.withValues(alpha: 0.30),
                          blurRadius: 12,
                          spreadRadius: 1,
                        ),
                      ]
                    : [],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(cat.icon, color: active ? cat.color : Colors.white38, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    cat.id,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                      letterSpacing: 1.4,
                      color: active ? cat.color : Colors.white38,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ─── IDLE STATE (no query) ────────────────────────────────────────────────
  Widget _buildIdleState() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        // Recent searches
        if (_recentSearches.isNotEmpty) ...[
          _SectionLabel(
            label: 'RECENT',
            trailing: GestureDetector(
              onTap: _clearAllSearches,
              child: Text(
                'CLEAR ALL',
                style: GoogleFonts.outfit(
                  color: const Color(0xFFFF4785),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: _recentSearches.map((item) => GestureDetector(
              onTap: () { _searchController.text = item; _saveSearch(item); },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.10), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.history_rounded, color: Colors.white30, size: 13),
                    const SizedBox(width: 6),
                    Text(item, style: GoogleFonts.outfit(color: Colors.white70, fontSize: 13)),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _deleteSearch(item),
                      child: const Icon(Icons.close_rounded, color: Colors.white24, size: 13),
                    ),
                  ],
                ),
              ),
            )).toList(),
          ),
          const SizedBox(height: 32),
        ],

        // Trending
        const _SectionLabel(label: 'TRENDING NOW'),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _trendingKeywords.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 3.4,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemBuilder: (_, i) {
            final colors = [
              const Color(0xFF00F0FF), const Color(0xFFFF6B35),
              const Color(0xFFFFD700), const Color(0xFF7B2FFF),
              const Color(0xFFFF4785), const Color(0xFF00FF88),
              const Color(0xFF4FC3F7), const Color(0xFFBB88FF),
            ];
            final c = colors[i % colors.length];
            return GestureDetector(
              onTap: () { _searchController.text = _trendingKeywords[i]; _saveSearch(_trendingKeywords[i]); },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.withValues(alpha: 0.20), width: 1),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6, height: 6,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: c),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _trendingKeywords[i],
                        style: GoogleFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(Icons.trending_up_rounded, color: c.withValues(alpha: 0.7), size: 14),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // ─── RESULTS ──────────────────────────────────────────────────────────────
  Widget _buildResults(
    List<Map<String, dynamic>> movies,
    List<Map<String, dynamic>> buzz,
    List<Map<String, dynamic>> reviews,
  ) {
    final showMovies  = (_activeCategory == 'ALL' || _activeCategory == 'MOVIES')  && movies.isNotEmpty;
    final showBuzz    = (_activeCategory == 'ALL' || _activeCategory == 'BUZZ')    && buzz.isNotEmpty;
    final showReviews = (_activeCategory == 'ALL' || _activeCategory == 'REVIEWS') && reviews.isNotEmpty;
    final showPeople  = (_activeCategory == 'ALL' || _activeCategory == 'PEOPLE');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // People
        if (showPeople) ...[
          if (_isPeopleLoading) ...[
            _SectionLabel(label: 'PEOPLE', color: const Color(0xFF7B2FFF)),
            const SizedBox(height: 10),
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: CircularProgressIndicator(
                    color: Color(0xFF7B2FFF), strokeWidth: 2),
              ),
            ),
          ] else if (_people.isNotEmpty) ...[
            _SectionLabel(label: 'PEOPLE', color: const Color(0xFF7B2FFF)),
            const SizedBox(height: 10),
            ..._people.map(_buildPersonTile),
            const SizedBox(height: 20),
          ],
        ],

        // Movies
        if (showMovies) ...[
          _SectionLabel(label: 'MOVIES', color: const Color(0xFFFF6B35)),
          const SizedBox(height: 10),
          ...movies.map(_buildMovieTile),
          const SizedBox(height: 20),
        ],

        // Buzz
        if (showBuzz) ...[
          _SectionLabel(label: 'INDUSTRY BUZZ', color: const Color(0xFFFFD700)),
          const SizedBox(height: 10),
          ...buzz.map(_buildBuzzTile),
          const SizedBox(height: 20),
        ],

        // Reviews
        if (showReviews) ...[
          _SectionLabel(label: 'REVIEWS', color: const Color(0xFFFF4785)),
          const SizedBox(height: 10),
          ...reviews.map(_buildReviewTile),
          const SizedBox(height: 20),
        ],

        // No results in this category
        if (!showMovies && !showBuzz && !showReviews &&
            !_isPeopleLoading && _people.isEmpty)
          _buildEmptyState(),
      ],
    );
  }

  // ─── TILES ────────────────────────────────────────────────────────────────

  // Person tile
  Widget _buildPersonTile(Map<String, dynamic> user) {
    final handle   = user['handle'] ?? user['userHandle'] ?? '@user';
    final name     = user['name'] ?? user['userName'] ?? 'CineUser';
    final avatar   = user['avatar'] ?? user['userAvatar'] ?? '';
    final bio      = user['bio'] ?? '';
    final verified = user['isVerified'] == true;

    return GestureDetector(
      onTap: () {
        _saveSearch(name);
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => ProfileScreen(userHandle: handle, initialName: name, initialAvatar: avatar),
        ));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: _cardDeco(const Color(0xFF7B2FFF)),
        child: Row(
          children: [
            // Avatar
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF7B2FFF), Color(0xFF00C3FF)],
                ),
              ),
              child: CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFF0D0D1A),
                backgroundImage: avatar.isNotEmpty ? CachedNetworkImageProvider(avatar) : null,
                child: avatar.isEmpty
                    ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))
                    : null,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(name,
                          style: GoogleFonts.outfit(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (verified) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.verified_rounded, color: Color(0xFF4FC3F7), size: 15),
                    ],
                  ]),
                  const SizedBox(height: 2),
                  Text(handle,
                      style: GoogleFonts.outfit(color: const Color(0xFF7B2FFF), fontSize: 12.5, fontWeight: FontWeight.w500)),
                  if (bio.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(bio,
                        style: GoogleFonts.outfit(color: Colors.white38, fontSize: 12),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white24, size: 14),
          ],
        ),
      ),
    );
  }

  // Movie tile
  Widget _buildMovieTile(Map<String, dynamic> movie) {
    final rating = double.tryParse((movie['rating'] ?? '0').toString()) ?? 0.0;
    return GestureDetector(
      onTap: () {
        _saveSearch(movie['title'] ?? '');
        Navigator.push(context, MaterialPageRoute(builder: (_) => HeroMovieInfoScreen(movie: movie)));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: _cardDeco(const Color(0xFFFF6B35)),
        child: Row(
          children: [
            // Poster
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: movie['image'] ?? '',
                width: 58, height: 80, fit: BoxFit.cover,
                placeholder: (context, url) => Container(color: Colors.white.withValues(alpha: 0.05)),
                errorWidget: (context, url, e) => Container(
                  width: 58, height: 80, color: Colors.white.withValues(alpha: 0.05),
                  child: const Icon(Icons.movie_rounded, color: Colors.white24, size: 24),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(movie['title'] ?? 'Unknown',
                      style: GoogleFonts.outfit(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(movie['tags'] ?? 'Drama',
                      style: GoogleFonts.outfit(color: Colors.white38, fontSize: 12),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  Row(children: [
                    const Icon(Icons.star_rounded, color: Color(0xFFFFD700), size: 14),
                    const SizedBox(width: 4),
                    Text(rating.toStringAsFixed(1),
                        style: GoogleFonts.outfit(color: const Color(0xFFFFD700), fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 12),
                    const Icon(Icons.calendar_today_rounded, color: Colors.white24, size: 11),
                    const SizedBox(width: 4),
                    Text(movie['releaseYear'] ?? '2024',
                        style: GoogleFonts.outfit(color: Colors.white30, fontSize: 12)),
                  ]),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFF6B35).withValues(alpha: 0.12),
              ),
              child: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFFF6B35), size: 12),
            ),
          ],
        ),
      ),
    );
  }

  // Buzz tile
  Widget _buildBuzzTile(Map<String, dynamic> post) {
    return GestureDetector(
      onTap: () {
        _saveSearch(_searchQuery);
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => BuzzDetailsScreen(post: post, accentColor: const Color(0xFFFFD700)),
        ));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: _cardDeco(const Color(0xFFFFD700)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFD700).withValues(alpha: 0.12),
              ),
              child: const Icon(Icons.bolt_rounded, color: Color(0xFFFFD700), size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(post['title'] ?? 'Industry Update',
                      style: GoogleFonts.outfit(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.bold),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 5),
                  Text(post['desc'] ?? post['description'] ?? '',
                      style: GoogleFonts.outfit(color: Colors.white38, fontSize: 12.5),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if ((post['image'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: post['image'],
                  width: 52, height: 52, fit: BoxFit.cover,
                  errorWidget: (context, url, e) => const SizedBox(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Review tile
  Widget _buildReviewTile(Map<String, dynamic> review) {
    final ratingVal = double.tryParse((review['rating'] ?? '0').toString()) ?? 0.0;
    return GestureDetector(
      onTap: () {
        _saveSearch(_searchQuery);
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => MovieDetailsScreen(
            movie: review,
            heroTag: 'search_review_${review['id'] ?? DateTime.now().millisecondsSinceEpoch}',
          ),
        ));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: _cardDeco(const Color(0xFFFF4785)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(review['movieTitle'] ?? 'Unnamed',
                      style: GoogleFonts.outfit(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold)),
                ),
                Row(
                  children: List.generate(5, (i) => Icon(
                    i < ratingVal / 2 ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: const Color(0xFFFF4785), size: 13,
                  )),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(review['comment'] ?? '',
                style: GoogleFonts.outfit(color: Colors.white38, fontSize: 13),
                maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Row(children: [
              Text('By ${review['userName'] ?? review['author'] ?? 'CineUser'}',
                  style: GoogleFonts.outfit(color: Colors.white24, fontSize: 11)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF4785).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(review['genre'] ?? 'General',
                    style: GoogleFonts.outfit(color: const Color(0xFFFF4785), fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  // ─── EMPTY STATE ──────────────────────────────────────────────────────────
  Widget _buildEmptyState() {
    final cat = _activeCat;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80, height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cat.color.withValues(alpha: 0.08),
                border: Border.all(color: cat.color.withValues(alpha: 0.20), width: 1.5),
              ),
              child: Icon(Icons.search_off_rounded, color: cat.color.withValues(alpha: 0.5), size: 36),
            ),
            const SizedBox(height: 20),
            Text(
              "Nothing found for\n\"$_searchQuery\"",
              style: GoogleFonts.outfit(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Try a different filter or check your spelling.',
              style: GoogleFonts.outfit(color: Colors.white38, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            GestureDetector(
              onTap: () {
                _searchController.clear();
                setState(() { _searchQuery = ''; _people = []; });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white.withValues(alpha: 0.07),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Text('Clear Search',
                    style: GoogleFonts.outfit(color: Colors.white70, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── SHIMMER LOADING ──────────────────────────────────────────────────────
  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: 5,
      itemBuilder: (_, i) => AnimatedBuilder(
        animation: _shimmerAnim,
        builder: (context, child) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          height: 90,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: [
                Colors.white.withValues(alpha: 0.04),
                Colors.white.withValues(alpha: 0.09),
                Colors.white.withValues(alpha: 0.04),
              ],
              stops: [
                (_shimmerAnim.value - 0.5).clamp(0.0, 1.0),
                _shimmerAnim.value.clamp(0.0, 1.0),
                (_shimmerAnim.value + 0.5).clamp(0.0, 1.0),
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
      ),
    );
  }

  // ─── HELPERS ──────────────────────────────────────────────────────────────
  BoxDecoration _cardDeco(Color accent) => BoxDecoration(
    borderRadius: BorderRadius.circular(18),
    color: Colors.white.withValues(alpha: 0.04),
    border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1),
    boxShadow: [
      BoxShadow(
        color: accent.withValues(alpha: 0.05),
        blurRadius: 20,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

// ─── SUPPORTING TYPES ─────────────────────────────────────────────────────────
class _Cat {
  final String id;
  final IconData icon;
  final Color color;
  const _Cat(this.id, this.icon, this.color);
}

class _Orb extends StatelessWidget {
  final double size;
  final Color color;
  final double blur;
  const _Orb({required this.size, required this.color, required this.blur});

  @override
  Widget build(BuildContext context) => Container(
    width: size, height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: color, blurRadius: blur, spreadRadius: blur * 0.4)],
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  final String label;
  final Color? color;
  final Widget? trailing;
  const _SectionLabel({required this.label, this.color, this.trailing});

  @override
  Widget build(BuildContext context) {
    final c = color ?? const Color(0xFF00F0FF);
    return Row(
      children: [
        Container(
          width: 3, height: 14,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(2),
            boxShadow: [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 6)],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
        const Spacer(),
        // ignore: use_null_aware_elements
        if (trailing != null) trailing!,
      ],
    );
  }
}
