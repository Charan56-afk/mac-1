import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_application_1/firebase_options.dart';
import 'package:flutter_application_1/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- IMPORTS ---
// Ensure these files exist in your project folder
import 'package:flutter_application_1/features/feed/home_screen_v2.dart';
import 'package:flutter_application_1/features/profile/profile_screen.dart';
import 'package:flutter_application_1/features/social/direct_messages_screen.dart';
import 'package:flutter_application_1/services/http_cache_service.dart';
import 'package:flutter_application_1/services/in_app_messaging_service.dart';
import 'package:flutter_application_1/services/deep_link_service.dart';

import 'package:flutter_application_1/features/social/theatre_responses_screen.dart';
import 'package:flutter_application_1/features/social/add_review_screen.dart';
import 'package:flutter_application_1/features/feed/cinema_search_screen.dart';
import 'package:flutter_application_1/features/splash/splash_screen.dart';
import 'package:flutter_application_1/features/auth/login_screen.dart';
import 'package:flutter_application_1/features/movies/movie_details_screen.dart';
import 'package:flutter_application_1/features/movies/cinematic_details_screen.dart';
import 'package:flutter_application_1/features/live/go_live_screen.dart';
import 'package:flutter_application_1/core/utils.dart'; // [New] Utils
import 'package:flutter_application_1/features/booking/ticket_booking/my_tickets_screen.dart';
import 'package:flutter_application_1/widgets/pulsing_live_badge.dart';
import 'package:flutter_application_1/features/movies/guess_movie_game_screen.dart';
import 'package:flutter_application_1/features/live/live_video_player_screen.dart';
import 'package:flutter_application_1/features/live/live_stream_viewer_screen.dart';
import 'package:flutter_application_1/core/theme_provider.dart'; // [New] Theme Provider
import 'package:flutter_application_1/widgets/shimmer_loader.dart';
import 'package:flutter_application_1/widgets/screen_state_mixin.dart';
import 'package:flutter_application_1/widgets/connectivity_wrapper.dart';
import 'package:flutter_application_1/services/connectivity_service.dart';
import 'package:flutter_application_1/widgets/scale_tap.dart';
import 'package:flutter_application_1/widgets/animated_indexed_stack.dart';
import 'package:flutter_application_1/core/constants.dart';
import 'package:flutter_application_1/services/app_settings.dart';
import 'package:flutter_application_1/screens/settings_screen.dart';

import 'package:media_kit/media_kit.dart'; // [New] MediaKit

import 'package:flutter_application_1/core/app_config.dart';
import 'package:flutter_application_1/services/notification_service.dart';

// Global navigator key for notification tap navigation
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint("Firebase initializeApp error: $e");
  }

  try {
    MediaKit.ensureInitialized();
  } catch (e) {
    debugPrint("Failed to initialize MediaKit: $e");
  }

  try {
    await AppConfig.init(); // Load server host from prefs
  } catch (e) {
    debugPrint("AppConfig init error: $e");
  }

  try {
    await ThemeController.init();
  } catch (e) {
    debugPrint("ThemeController init error: $e");
  }

  try {
    await AppSettings.instance.init();
  } catch (e) {
    debugPrint("AppSettings init error: $e");
  }

  try {
    await ConnectivityService.instance.initialize();
  } catch (e) {
    debugPrint("ConnectivityService init error: $e");
  }

  try {
    await HttpCacheService.initialize();
  } catch (e) {
    debugPrint("HttpCacheService init error: $e");
  }

  try {
    NotificationService.navigatorKey = navigatorKey;
    await NotificationService.initialize();
  } catch (e) {
    debugPrint("NotificationService init error: $e");
  }

  try {
    await InAppMessagingService.initialize();
  } catch (e) {
    debugPrint("InAppMessagingService init error: $e");
  }

  try {
    await DeepLinkService.initialize(navKey: navigatorKey);
  } catch (e) {
    debugPrint("DeepLinkService init error: $e");
  }

  try {
    // Lock entire app to portrait. Only fullscreen video screens unlock temporarily.
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  } catch (e) {
    debugPrint("SystemChrome setPreferredOrientations error: $e");
  }

  runApp(const CineSocialApp());
}

class CineSocialApp extends StatelessWidget {
  const CineSocialApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.themeNotifier,
      builder: (_, ThemeMode currentMode, c) {
        return ValueListenableBuilder<Locale>(
          valueListenable: LocaleController.localeNotifier,
          builder: (_, Locale currentLocale, c2) {
            return MaterialApp(
              navigatorKey: navigatorKey,
              scrollBehavior: AppScrollBehavior(),
              debugShowCheckedModeBanner: false,
              title: 'CineSocial',
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: currentMode,
              locale: currentLocale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const SplashScreen(),
              routes: {
                '/login': (_) => const LoginScreen(),
              },
              builder: (context, child) =>
                  ConnectivityWrapper(child: child ?? const SizedBox.shrink()),
            );
          },
        );
      },
    );
  }
}

// --- MAIN SCREEN (TABS) ---
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  bool _navVisible = true;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Exposed so child screens can read nav visibility if needed.
  static final ValueNotifier<bool> navVisible = ValueNotifier(true);

  @override
  void initState() {
    super.initState();
    // Register device push token to backend for active user
    NotificationService.registerToken();
  }

  void _onTabTap(int index) {
    if (index == _currentIndex) return;
    _setNavVisible(true); // always restore on tab switch
    HomeScreenV2.pauseVideo.value = index != 0;
    setState(() => _currentIndex = index);
  }

  void _setNavVisible(bool visible) {
    if (visible == _navVisible) return;
    setState(() => _navVisible = visible);
    navVisible.value = visible;
  }

  // ── Direction-based scroll handler (no offset tracking) ──────────────────
  bool _onScrollNotification(ScrollNotification n) {
    if (n is UserScrollNotification) {
      if (n.direction == ScrollDirection.reverse) {
        _setNavVisible(false); // user scrolling down → hide
      } else if (n.direction == ScrollDirection.forward) {
        _setNavVisible(true);  // user scrolling up → show
      }
    }
    // Always show when scrolled back to the very top
    if (n is ScrollEndNotification && n.metrics.pixels <= 0) {
      _setNavVisible(true);
    }
    return false;
  }

  // ─── Cinematic top bar ────────────────────────────────────────────────────
  Widget _buildCinematicHeader(BuildContext context) {
    final isDark = CineTheme.isDark(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? [
                      CineColors.bgDepth.withValues(alpha: 0.95),
                      CineColors.bgVoid.withValues(alpha: 0.90),
                    ]
                  : [
                      Colors.white.withValues(alpha: 0.97),
                      const Color(0xFFF3F0FF).withValues(alpha: 0.95),
                    ],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                // ── Ember film-strip bottom accent line ──
                Positioned(
                  bottom: 0, left: 0, right: 0,
                  child: Container(
                    height: 1,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          CineColors.accentEmber,
                          CineColors.accentNebula,
                          CineColors.accentIce,
                          CineColors.accentEmber,
                          Colors.transparent,
                        ],
                        stops: [0.0, 0.15, 0.45, 0.65, 0.85, 1.0],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 58,
                  child: Row(
                    children: [
                      const SizedBox(width: 6),
                      // ── Menu button ──
                      _headerIconBtn(
                        icon: Icons.menu_rounded,
                        onTap: () => _scaffoldKey.currentState?.openDrawer(),
                        glowColor: CineColors.accentNebula,
                      ),
                      const SizedBox(width: 8),
                      // ── Theatre shortcut ──
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const TheatreResponsesScreen(),
                          ),
                        ),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [CineColors.accentEmber, CineColors.accentCoral],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: CineColors.accentEmber.withValues(alpha: 0.45),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.movie_filter_rounded, color: Colors.white, size: 15),
                        ),
                      ),
                      // ── Title ──
                      Expanded(
                        child: Center(
                          child: ShaderMask(
                            shaderCallback: (b) => const LinearGradient(
                              colors: [
                                CineColors.accentEmber,   // orange
                                CineColors.accentStar,    // gold
                                CineColors.accentNebula,  // purple
                                CineColors.accentIce,     // cyan
                                CineColors.accentCoral,   // pink-red
                              ],
                              stops: [0.0, 0.25, 0.5, 0.75, 1.0],
                            ).createShader(b),
                            child: Text(
                              AppLocalizations.of(context).appName.toUpperCase(),
                              style: GoogleFonts.outfit(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 4,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // ── Right actions ──
                      _headerIconBtn(
                        icon: Icons.school_rounded,
                        glowColor: CineColors.accentStar,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CinemaKnowledgeScreen()),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _headerIconBtn(
                        icon: Icons.search_rounded,
                        glowColor: CineColors.accentIce,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CinemaSearchScreen()),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _headerIconBtn({required IconData icon, required Color glowColor, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: glowColor.withValues(alpha: 0.08),
          border: Border.all(color: glowColor.withValues(alpha: 0.25), width: 1),
          boxShadow: [
            BoxShadow(color: glowColor.withValues(alpha: 0.18), blurRadius: 12),
          ],
        ),
        child: Icon(icon, color: glowColor, size: 18),
      ),
    );
  }

  // ─── PREMIUM BOTTOM NAV content (height collapse handled by call-site) ────
  // ─── COMPACT ULTRA-TRANSPARENT GLASSMORPHIC NAV ───────────────────────
  Widget _buildBottomNav(BuildContext context) {
    const items = [
      _NavItem(icon: Icons.home_outlined,      activeIcon: Icons.home_rounded,     label: 'HOME',     color: Color(0xFF00FF88)),
      _NavItem(icon: Icons.forum_outlined,     activeIcon: Icons.forum_rounded,    label: 'MESSAGES', color: Color(0xFF00F0FF)),
      _NavItem(icon: Icons.show_chart_rounded, activeIcon: Icons.insights_rounded, label: 'INSIGHT',  color: CineColors.accentNebula),
      _NavItem(icon: Icons.person_outline,     activeIcon: Icons.person_rounded,   label: 'PROFILE',  color: CineColors.accentIce),
    ];

    final bottomPad  = MediaQuery.of(context).padding.bottom;
    final activeColor = items[_currentIndex].color;

    return Padding(
      padding: EdgeInsets.only(
        left: 44,
        right: 44,
        bottom: (bottomPad > 0 ? bottomPad : 10) + 16,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 350),
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              final containerW = constraints.maxWidth;
              // Symmetric inner horizontal padding to protect against capsule curved ends
              const hPadding = 8.0;
              final availableW = containerW - (hPadding * 2);
              final tabW = availableW / items.length;

              // Refined, perfectly centered pill indicator with comfortable clearance
              final pillW = (tabW - 10.0).clamp(46.0, 58.0);
              final pillLeft = hPadding + (tabW * _currentIndex) + ((tabW - pillW) / 2);

              return Container(
                height: 54,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 16,
                      spreadRadius: 0,
                      offset: const Offset(0, 4),
                    ),
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.18),
                      blurRadius: 20,
                      spreadRadius: -2,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        color: CineTheme.navBackground(context),
                        border: Border.all(
                          color: CineTheme.navBorder(context),
                          width: 1.0,
                        ),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // ── 1. Slim Active Segment Pill (Perfect symmetry & alignment) ──
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                            left: pillLeft,
                            top: 6,
                            bottom: 6,
                            width: pillW,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(21),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    activeColor.withValues(alpha: 0.35),
                                    activeColor.withValues(alpha: 0.15),
                                  ],
                                ),
                                border: Border.all(
                                  color: activeColor.withValues(alpha: 0.55),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: activeColor.withValues(alpha: 0.30),
                                    blurRadius: 12,
                                    spreadRadius: 0.5,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // ── 2. Tab Items (perfectly aligned with pill) ─────────
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: hPadding),
                            child: Row(
                              children: List.generate(items.length, (i) {
                                final item     = items[i];
                                final isActive = _currentIndex == i;
                                return Expanded(
                                  child: GestureDetector(
                                    onTap:    () => _onTabTap(i),
                                    behavior: HitTestBehavior.opaque,
                                    child: Center(
                                      child: AnimatedScale(
                                        scale:    isActive ? 1.12 : 0.95,
                                        duration: const Duration(milliseconds: 240),
                                        curve:    Curves.easeOutBack,
                                        child: isActive
                                            ? ShaderMask(
                                                blendMode: BlendMode.srcIn,
                                                shaderCallback: (b) => LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [Colors.white, item.color],
                                                ).createShader(b),
                                                child: Icon(item.activeIcon, size: 22),
                                              )
                                            : Icon(
                                                item.icon,
                                                size: 21,
                                                color: CineTheme.navInactiveIcon(context),
                                              ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: const SideMenuDrawer(),
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          // ── Tab content ──
          NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 58,
              ),
              child: RepaintBoundary(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragEnd: (details) {
                    final vel = details.primaryVelocity ?? 0;
                    if (vel < -300) {
                      final next = (_currentIndex + 1).clamp(0, 3);
                      _onTabTap(next);
                    } else if (vel > 300) {
                      final prev = (_currentIndex - 1).clamp(0, 3);
                      _onTabTap(prev);
                    }
                  },
                  child: AnimatedIndexedStack(
                    index: _currentIndex,
                    children: const [
                      HomeScreenV2(),
                      DirectMessagesScreen(),
                      InsightScreen(),
                      ProfileScreen(),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // ── Cinematic top header overlay ──
          Positioned(
            top: 0, left: 0, right: 0,
            child: _buildCinematicHeader(context),
          ),
          // ── Floating Glassmorphic Capsule Navigation Bar (Kinetic Depth Fade) ──
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: IgnorePointer(
              ignoring: !_navVisible,
              child: AnimatedSlide(
                offset: _navVisible ? Offset.zero : const Offset(0, 0.65),
                duration: Duration(milliseconds: _navVisible ? 380 : 250),
                curve: _navVisible ? Curves.easeOutBack : Curves.easeInOutCubic,
                child: AnimatedScale(
                  scale: _navVisible ? 1.0 : 0.88,
                  duration: Duration(milliseconds: _navVisible ? 380 : 250),
                  curve: _navVisible ? Curves.easeOutBack : Curves.easeInOutCubic,
                  child: AnimatedOpacity(
                    opacity: _navVisible ? 1.0 : 0.0,
                    duration: Duration(milliseconds: _navVisible ? 320 : 200),
                    curve: _navVisible ? Curves.easeOutCubic : Curves.easeInCubic,
                    child: _buildBottomNav(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
} // end _MainScreenState

/// Data holder for a single bottom-nav tab.
class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final Color color;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.color,
  });
}

// --- SCREEN: TOLLYWOOD TECH KNOWLEDGE (CLEAN VERSION) ---
class CinemaKnowledgeScreen extends StatefulWidget {
  const CinemaKnowledgeScreen({super.key});

  @override
  State<CinemaKnowledgeScreen> createState() => _CinemaKnowledgeScreenState();
}

class _CinemaKnowledgeScreenState extends State<CinemaKnowledgeScreen>
    with ScreenStateMixin {
  List<dynamic> topics = [];

  @override
  void initState() {
    super.initState();
    fetchTopics();
  }

  Future<void> fetchTopics() async {
    await handleApiState(
      cacheKey: 'tollywood_tech_cache',
      fetchData: () =>
          HttpCacheService.get(Uri.parse(AppConstants.tollywoodTech)),
      onDataParsed: (decodedData) {
        if (decodedData is List) {
          topics = decodedData;
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CineColors.bgVoid,
      appBar: AppBar(
        title: ShaderMask(
          shaderCallback: (b) => const LinearGradient(
            colors: [CineColors.accentEmber, CineColors.accentIce],
          ).createShader(b),
          child: Text(
            "CINEMA TECH",
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
              fontSize: 18,
              color: Colors.white,
            ),
          ),
        ),
        backgroundColor: CineColors.bgDepth,
        elevation: 0,
        centerTitle: true,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: CineColors.accentNebula.withValues(alpha: 0.12),
              border: Border.all(color: CineColors.accentNebula.withValues(alpha: 0.3), width: 1),
            ),
            child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 16),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, CineColors.accentEmber, CineColors.accentIce, Colors.transparent],
              ),
            ),
          ),
        ),
      ),
      body: buildScreenState(
        onRetry: fetchTopics,
        buildLoading: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          itemCount: 3,
          itemBuilder: (_, _) => const FeedCardSkeleton(),
        ),
        buildSuccess: () => ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          itemCount: topics.length,
          itemBuilder: (context, index) {
            final item = topics[index];
            return Container(
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.6),
                    blurRadius: 24,
                    spreadRadius: -4,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: CineColors.accentNebula.withValues(alpha: 0.08),
                    blurRadius: 20,
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Stack(
                  children: [
                    // Image
                    CachedNetworkImage(
                      imageUrl: item['image'] ?? '',
                      height: 260,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.low,
                      placeholder: (c, u) => Container(
                        height: 260,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              CineColors.bgElevated,
                              CineColors.bgGlass,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: CineColors.accentNebula,
                            strokeWidth: 2,
                          ),
                        ),
                      ),
                      errorWidget: (c, u, e) => Container(
                        height: 260,
                        color: CineColors.bgElevated,
                        child: const Icon(Icons.broken_image_rounded, color: Colors.white24, size: 50),
                      ),
                    ),
                    // Gradient overlay
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              CineColors.bgVoid.withValues(alpha: 0.5),
                              CineColors.bgVoid.withValues(alpha: 0.95),
                            ],
                            stops: const [0.0, 0.55, 1.0],
                          ),
                        ),
                      ),
                    ),
                    // Text content over image
                    Positioned(
                      bottom: 0, left: 0, right: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [CineColors.accentEmber, CineColors.accentCoral],
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'TECH UPDATE',
                                style: GoogleFonts.outfit(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              item['title'] ?? 'Tech Update',
                              style: GoogleFonts.outfit(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item['desc'] ?? '',
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                color: CineColors.textSecondary,
                                height: 1.5,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Border overlay
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: CineColors.glassBorder, width: 1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// --- ANALYTICS SHEET (Pie Chart Theme) ---
class AnalyticsSheet extends StatefulWidget {
  const AnalyticsSheet({super.key});
  @override
  State<AnalyticsSheet> createState() => _AnalyticsSheetState();
}

class _AnalyticsSheetState extends State<AnalyticsSheet> with ScreenStateMixin {
  Map<String, double> genreStats = {};
  int touchedIndex = -1; // For touch interactions on the pie chart

  // --- THEME COLORS ---
  final Color kBgColor = const Color(0xFF0F0F1A); // Deeper dark blue
  final Color kPrimary = const Color(0xFF00F0FF); // Neon Cyan
  final Color kSecondary = const Color(0xFFFF0055); // Neon Pink
  final List<Color> kPieColors = [
    const Color(0xFF00F0FF), // Cyan
    const Color(0xFFFF0055), // Pink
    const Color(0xFFFFD700), // Gold
    const Color(0xFF9D00FF), // Purple
    const Color(0xFF00FF88), // Green
  ];

  @override
  void initState() {
    super.initState();
    _calculateStats();
  }

  Future<void> _calculateStats() async {
    final prefs = await SharedPreferences.getInstance();
    final myHandle = (prefs.getString('profile_handle') ??
        prefs.getString('userHandle') ??
        prefs.getString('handle') ??
        '@cineuser').replaceAll('@', '').toLowerCase();

    await handleApiState(
      cacheKey: 'analytics_reviews_cache',
      fetchData: () => HttpCacheService.get(Uri.parse(AppConstants.reviews)),
      onDataParsed: (decodedData) {
        if (decodedData is List) {
          List myReviews = decodedData
              .where((r) => r['user']?.toString().replaceAll('@', '').toLowerCase() == myHandle)
              .toList();
          Map<String, int> counts = {};
          for (var r in myReviews) {
            String genreString = r['genre'] ?? "General";
            List<String> genres = genreString
                .split(',')
                .map((e) => e.trim())
                .toList();
            for (var g in genres) {
              counts[g] = (counts[g] ?? 0) + 1;
            }
          }
          int total = counts.values.fold(0, (a, b) => a + b);
          genreStats = counts.map(
            (key, value) => MapEntry(key, total > 0 ? value / total : 0.0),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.65,
      decoration: BoxDecoration(
        color: CineColors.bgDepth,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
        border: Border(
          top: BorderSide(color: CineColors.glassHighlight, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: CineColors.accentNebula.withValues(alpha: 0.12),
            blurRadius: 30,
            spreadRadius: 5,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [CineColors.accentNebula, CineColors.accentIce],
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [CineColors.accentNebula, CineColors.accentIce],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: CineColors.accentNebula.withValues(alpha: 0.4),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.donut_large_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                ShaderMask(
                  shaderCallback: (b) => const LinearGradient(
                    colors: [Colors.white, CineColors.accentIce],
                  ).createShader(b),
                  child: Text(
                    "GENRE STATS",
                    style: GoogleFonts.outfit(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Chart
            Expanded(
              child: buildScreenState(
                onRetry: _calculateStats,
                buildLoading: Center(
                  child: CircularProgressIndicator(
                    color: CineColors.accentNebula,
                    strokeWidth: 2,
                  ),
                ),
                buildSuccess: () => genreStats.isEmpty
                    ? Center(
                        child: Text(
                          "No Data",
                          style: GoogleFonts.outfit(color: CineColors.textMuted),
                        ),
                      )
                    : Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: PieChart(
                                PieChartData(
                                  pieTouchData: PieTouchData(
                                    touchCallback: (FlTouchEvent event, pieTouchResponse) {
                                      setState(() {
                                        if (!event.isInterestedForInteractions ||
                                            pieTouchResponse == null ||
                                            pieTouchResponse.touchedSection == null) {
                                          touchedIndex = -1;
                                          return;
                                        }
                                        touchedIndex = pieTouchResponse.touchedSection!.touchedSectionIndex;
                                      });
                                    },
                                  ),
                                  borderData: FlBorderData(show: false),
                                  sectionsSpace: 3,
                                  centerSpaceRadius: 44,
                                  sections: _showingSections(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            flex: 2,
                            child: ListView(
                              children: genreStats.entries.map((e) {
                                final index = genreStats.keys.toList().indexOf(e.key);
                                final color = kPieColors[index % kPieColors.length];
                                final pct = (e.value * 100).toStringAsFixed(1);
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: color,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: color.withValues(alpha: 0.5),
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          e.key,
                                          style: GoogleFonts.outfit(
                                            color: CineColors.textSecondary,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        "$pct%",
                                        style: GoogleFonts.outfit(
                                          color: color,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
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

  List<PieChartSectionData> _showingSections() {
    return genreStats.entries.map((e) {
      final index = genreStats.keys.toList().indexOf(e.key);
      final isTouched = index == touchedIndex;
      final fontSize = isTouched ? 18.0 : 14.0;
      final radius = isTouched ? 64.0 : 52.0;
      final color = kPieColors[index % kPieColors.length];
      final pct = (e.value * 100).toStringAsFixed(0);

      return PieChartSectionData(
        color: color,
        value: e.value,
        title: '$pct%',
        radius: radius,
        titleStyle: GoogleFonts.outfit(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          color: Colors.white,
          shadows: [const Shadow(color: Colors.black, blurRadius: 4)],
        ),
      );
    }).toList();
  }
}

// --- FEED SCREEN ---
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});
  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with ScreenStateMixin {
  List posts = [];
  String currentUserId = '@cineuser'; // Loaded from SharedPreferences

  @override
  void initState() {
    super.initState();
    // Load real user handle
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() {
        currentUserId = prefs.getString('profile_handle') ??
            prefs.getString('userHandle') ??
            prefs.getString('handle') ??
            '@cineuser';
      });
    });
    fetchPosts();
  }

  Future<void> fetchPosts() async {
    await handleApiState(
      cacheKey: 'feed_screen_posts',
      fetchData: () => HttpCacheService.get(Uri.parse(AppConstants.reviews)),
      onDataParsed: (decodedData) {
        if (decodedData is List) {
          posts = decodedData;
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return buildScreenState(
      onRetry: fetchPosts,
      buildLoading: ListView.builder(
        padding: const EdgeInsets.fromLTRB(10, 20, 10, 80),
        itemCount: 3,
        itemBuilder: (_, _) => const FeedCardSkeleton(),
      ),
      buildSuccess: () => RefreshIndicator(
        onRefresh: fetchPosts,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(10, 20, 10, 80),
          itemCount: posts.length,
          separatorBuilder: (c, i) => const SizedBox(height: 30),
          itemBuilder: (context, index) =>
              MoviePostCard(post: posts[index], currentUserId: currentUserId),
        ),
      ),
    );
  }
}

// --- SMART CARD WIDGET ---
class MoviePostCard extends StatefulWidget {
  final Map post;
  final String currentUserId;

  const MoviePostCard({
    super.key,
    required this.post,
    required this.currentUserId,
  });

  @override
  State<MoviePostCard> createState() => _MoviePostCardState();
}

class _MoviePostCardState extends State<MoviePostCard> {
  late bool isLiked;
  late int likeCount;
  late double currentRating;
  late List comments;
  DateTime _lastRatingCall = DateTime(2000);

  @override
  void initState() {
    super.initState();
    List likedBy = widget.post['likedBy'] ?? [];
    isLiked = likedBy.contains(widget.currentUserId);
    likeCount = widget.post['likes'] ?? 0;
    currentRating = (widget.post['rating'] ?? 0).toDouble();
    comments = widget.post['commentsList'] ?? [];
  }

  Future<void> _updateRating(double newRating) async {
    // Throttle: ignore if called within 2s
    final now = DateTime.now();
    if (now.difference(_lastRatingCall).inSeconds < 2) return;
    _lastRatingCall = now;

    setState(() {
      currentRating = newRating;
    });

    try {
      await http.put(
        Uri.parse('${AppConstants.reviews}/${widget.post['_id']}/rate'),
        headers: {"Content-Type": "application/json"},
        body: json.encode({"rating": newRating}),
      );
    } catch (e) {
      debugPrint("Rating failed: $e");
    }
  }

  void _showShareSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          height: 400,
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A2E).withValues(alpha: 0.98),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 20),
              Text(
                "SEND TO...",
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.builder(
                  itemCount: globalFriendsList.length,
                  itemBuilder: (context, index) {
                    final friend = globalFriendsList[index];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage: NetworkImage(friend['avatar']!),
                      ),
                      title: Text(
                        friend['name']!,
                        style: const TextStyle(color: Colors.white),
                      ),
                      trailing: const Icon(
                        Icons.send,
                        color: Color(0xFF00F0FF),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              "Sent '${widget.post['movieTitle']}' to ${friend['name']}!",
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCommentDialog() {
    TextEditingController commentController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A2E),
          title: Text(
            "Add Comment",
            style: GoogleFonts.outfit(color: Colors.white),
          ),
          content: TextField(
            controller: commentController,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText: "Type your thoughts...",
              hintStyle: TextStyle(color: Colors.white54),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF00F0FF)),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (commentController.text.isNotEmpty) {
                  final navigator = Navigator.of(context);
                  final url = Uri.parse(
                    '${AppConstants.reviews}/${widget.post['_id']}/comment',
                  );
                  await http.post(
                    url,
                    headers: {"Content-Type": "application/json"},
                    body: json.encode({
                      "user": widget.currentUserId,
                      "text": commentController.text,
                    }),
                  );
                  setState(() {
                    comments.add({
                      "user": widget.currentUserId,
                      "text": commentController.text,
                    });
                  });
                  navigator.pop();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00F0FF),
              ),
              child: const Text(
                "Post",
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildInteractiveStars() {
    return Row(
      children: List.generate(5, (index) {
        return GestureDetector(
          onTap: () => _updateRating((index + 1).toDouble()),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.0),
            child: Icon(
              index < currentRating ? Icons.star : Icons.star_border,
              color: Colors.amber,
              size: 22,
            ),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final movieTitle = widget.post['movieTitle'] ?? "Unknown Title";
    final comment = widget.post['comment'] ?? "No description";
    final posterUrl = widget.post['posterUrl'] ?? "";

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MovieDetailsScreen(
              movie: widget.post,
              heroTag: widget.post['_id'],
              showBookingButton: false,
            ),
          ),
        );
      },
      child: SizedBox(
        height: 520,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Main Card (Reverted to standard glow)
            Container(
              height: 480,
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                    blurRadius: 24,
                    spreadRadius: 1,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl: posterUrl,
                      fit: BoxFit.cover,
                      placeholder: (c, u) => Container(color: Colors.grey[900]),
                      errorWidget: (c, u, e) => Container(
                        color: Colors.grey[900],
                        child: const Icon(Icons.error),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.9),
                          ],
                        ),
                      ),
                    ),

                    // Interaction Layer
                    Positioned(
                      bottom: 20,
                      left: 20,
                      right: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            movieTitle,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF00F0FF),
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            comment,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 20),

                          // --- INTERACTION ROW ---
                          Row(
                            children: [
                              // Rating Stars
                              _buildInteractiveStars(),

                              const SizedBox(width: 15),

                              // Comments
                              GestureDetector(
                                onTap: _showCommentDialog,
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.chat_bubble_outline,
                                      color: Colors.white,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      "${comments.length}",
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const Spacer(),

                              // Share Button
                              GestureDetector(
                                onTap: _showShareSheet,
                                child: const Icon(
                                  Icons.send_rounded,
                                  color: Colors.white,
                                  size: 24,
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
          ],
        ),
      ),
    );
  }
}

// =========================================================
// --- INSIGHT SCREEN (3D CAROUSEL + NAVIGATION) ---
// =========================================================
class InsightScreen extends StatefulWidget {
  const InsightScreen({super.key});

  @override
  State<InsightScreen> createState() => _InsightScreenState();
}

class _InsightScreenState extends State<InsightScreen>
    with AutomaticKeepAliveClientMixin<InsightScreen> {
  @override
  bool get wantKeepAlive => true; // keep alive when switching tabs
  List showing = [];
  List events = [];
  List buzz = [];
  List liveStreams = [
    {
      'title': 'Pushpa 2 Trailer Launch - LIVE from Hyderabad',
      'host': 'Mythri Movie Makers',
      'viewers': '142K',
      'likes': '89K',
      'comments': '12K',
      'thumbnailUrl': 'https://picsum.photos/seed/pushpalive/400/225',
      'hostAvatar': 'https://picsum.photos/seed/mythri/100/100',
      'videoId': '1ZNgOGO1Lio',
    },
    {
      'title': 'SSMB 29 Press Meet - S.S. Rajamouli',
      'host': 'Telugu FilmNagar',
      'viewers': '85K',
      'likes': '45K',
      'comments': '8.5K',
      'thumbnailUrl': 'https://picsum.photos/seed/ssmb29live/400/225',
      'hostAvatar': 'https://picsum.photos/seed/tfn/100/100',
      'videoId': '8X2kIfS6fb8',
    },
    {
      'title': 'Devara Pre-Release Event - LIVE',
      'host': 'NTR Arts',
      'viewers': '210K',
      'likes': '150K',
      'comments': '45K',
      'thumbnailUrl': 'https://picsum.photos/seed/devaralive/400/225',
      'hostAvatar': 'https://picsum.photos/seed/ntrarts/100/100',
      'videoId': 'qNnVb8E5a5M',
    },
  ];
  bool isLoading = true;
  String _accountType = 'User';
  Timer? _livestreamPollTimer;
  bool _isFetchingLiveStreams = false;

  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.7);
    // Removed the global setState listener to prevent full screen rebuilds
    fetchHubData();
    _loadAccountType();

    // Periodically fetch active user streams in real-time every 30 seconds
    _livestreamPollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        _fetchLiveStreamsOnly();
      }
    });
  }

  Future<void> _loadAccountType() async {
    final type = await CacheUtility.getProfileValue('accountType');
    if (type != null && mounted) {
      setState(() => _accountType = type);
    }
  }

  @override
  void dispose() {
    _livestreamPollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _fetchLiveStreamsOnly() async {
    if (_isFetchingLiveStreams) return;
    _isFetchingLiveStreams = true;
    try {
      List userStreams = [];
      try {
        final liveResponse = await HttpCacheService.get(
          Uri.parse('${AppConstants.hub}/livestreams'),
          forceRefresh: true,
        );
        if (liveResponse.statusCode == 200) {
          userStreams = json.decode(liveResponse.body);
        }
      } catch (e) {
        debugPrint('Failed to load active livestreams in background: $e');
        return; // don't overwrite with old data if API failed
      }

      final List mockStreams = [
        {
          'title': 'Pushpa 2 Trailer Launch - LIVE from Hyderabad',
          'host': 'Mythri Movie Makers',
          'viewers': '142K',
          'likes': '89K',
          'comments': '12K',
          'thumbnailUrl': 'https://picsum.photos/seed/pushpalive/400/225',
          'hostAvatar': 'https://picsum.photos/seed/mythri/100/100',
          'videoId': '1ZNgOGO1Lio',
        },
        {
          'title': 'SSMB 29 Press Meet - S.S. Rajamouli',
          'host': 'Telugu FilmNagar',
          'viewers': '85K',
          'likes': '45K',
          'comments': '8.5K',
          'thumbnailUrl': 'https://picsum.photos/seed/ssmb29live/400/225',
          'hostAvatar': 'https://picsum.photos/seed/tfn/100/100',
          'videoId': '8X2kIfS6fb8',
        },
        {
          'title': 'Devara Pre-Release Event - LIVE',
          'host': 'NTR Arts',
          'viewers': '210K',
          'likes': '150K',
          'comments': '45K',
          'thumbnailUrl': 'https://picsum.photos/seed/devaralive/400/225',
          'hostAvatar': 'https://picsum.photos/seed/ntrarts/100/100',
          'videoId': 'qNnVb8E5a5M',
        },
      ];

      final combined = [...userStreams, ...mockStreams];

      if (mounted && json.encode(liveStreams) != json.encode(combined)) {
        setState(() {
          liveStreams = combined;
        });
      }
    } catch (e) {
      debugPrint('Background livestream fetch error: $e');
    } finally {
      _isFetchingLiveStreams = false;
    }
  }

  Future<void> fetchHubData() async {
    try {
      // 1. Fetch active user streams from live server (forceRefresh is true for real-time bypass)
      List userStreams = [];
      try {
        final liveResponse = await HttpCacheService.get(
          Uri.parse('${AppConstants.hub}/livestreams'),
          forceRefresh: true,
        );
        if (liveResponse.statusCode == 200) {
          userStreams = json.decode(liveResponse.body);
        }
      } catch (e) {
        debugPrint('Failed to load active livestreams: $e');
      }

      // 2. Fetch showing and events
      final response = await HttpCacheService.get(Uri.parse(AppConstants.hub));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            showing = data['showing'] ?? [];
            if (showing.isEmpty) {
              showing = [
                {
                  'title': 'Pushpa 2: The Rule',
                  'imageUrl': 'https://picsum.photos/seed/pushpa2/400/600',
                  'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
                  'status': 'Now Showing',
                  'statusColor': '4294961664',
                  'rating': 4.8,
                  'genre': 'Action / Drama',
                  'synopsis': 'The clash escalates as Pushpa Raj expands his syndicate empire.',
                },
                {
                  'title': 'Devara: Part 1',
                  'imageUrl': 'https://picsum.photos/seed/devara/400/600',
                  'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
                  'status': 'Trending #1',
                  'statusColor': '4278255615',
                  'rating': 4.6,
                  'genre': 'Action / Coastal Epic',
                  'synopsis': 'An epic saga set in coastal lands ruled by courage and fearlessness.',
                },
                {
                  'title': 'Kalki 2898 AD',
                  'imageUrl': 'https://picsum.photos/seed/kalki/400/600',
                  'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
                  'status': 'Blockbuster',
                  'statusColor': '4294953728',
                  'rating': 4.9,
                  'genre': 'Sci-Fi / Mythological',
                  'synopsis': 'A futuristic world set in 2898 AD where mythological destiny awaits.',
                },
              ];
            }
            events = data['events'] ?? [];

            // CORS-friendly movie event images (picsum.photos sends Access-Control-Allow-Origin: *)
            final List<String> eventImages = [
              'https://picsum.photos/seed/ssmb29/400/600',
              'https://picsum.photos/seed/vishwambhara/400/600',
              'https://picsum.photos/seed/pushpa2/400/600',
              'https://picsum.photos/seed/salaar2/400/600',
              'https://picsum.photos/seed/devara/400/600',
              'https://picsum.photos/seed/kalki/400/600',
            ];

            // If events is empty, add mock events with images
            if (events.isEmpty) {
              events = [
                {
                  'title': 'SSMB 29 (Rajamouli)',
                  'event': 'GLOBAL GLIMPSE REVEAL',
                  'dateLocation': 'Jan 08 \u2022 Tokyo / Online',
                  'imageUrl': eventImages[0],
                  'color': '4278255615',
                  'statusColor': '4278255615',
                },
                {
                  'title': 'Vishwambhara',
                  'event': 'MASS RELEASE DAY',
                  'dateLocation': 'Jan 10 \u2022 Worldwide',
                  'imageUrl': eventImages[1],
                  'color': '4294953728',
                  'statusColor': '4294953728',
                },
                {
                  'title': 'Pushpa 2 Premiere',
                  'event': 'RED CARPET EVENT',
                  'dateLocation': 'Jan 15 \u2022 Hyderabad',
                  'imageUrl': eventImages[2],
                  'color': '4294961664',
                  'statusColor': '4294961664',
                },
              ];
            } else {
              // Always override image URLs – external URLs are CORS-blocked on web
              for (int i = 0; i < events.length; i++) {
                events[i]['imageUrl'] = eventImages[i % eventImages.length];
              }
            }

            buzz = data['buzz'] ?? [];

            final List mockStreams = [
              {
                'title': 'Pushpa 2 Trailer Launch - LIVE from Hyderabad',
                'host': 'Mythri Movie Makers',
                'viewers': '142K',
                'likes': '89K',
                'comments': '12K',
                'thumbnailUrl': 'https://picsum.photos/seed/pushpalive/400/225',
                'hostAvatar': 'https://picsum.photos/seed/mythri/100/100',
                'videoId': '1ZNgOGO1Lio',
              },
              {
                'title': 'SSMB 29 Press Meet - S.S. Rajamouli',
                'host': 'Telugu FilmNagar',
                'viewers': '85K',
                'likes': '45K',
                'comments': '8.5K',
                'thumbnailUrl': 'https://picsum.photos/seed/ssmb29live/400/225',
                'hostAvatar': 'https://picsum.photos/seed/tfn/100/100',
                'videoId': '8X2kIfS6fb8',
              },
              {
                'title': 'Devara Pre-Release Event - LIVE',
                'host': 'NTR Arts',
                'viewers': '210K',
                'likes': '150K',
                'comments': '45K',
                'thumbnailUrl': 'https://picsum.photos/seed/devaralive/400/225',
                'hostAvatar': 'https://picsum.photos/seed/ntrarts/100/100',
                'videoId': 'qNnVb8E5a5M',
              },
            ];

            liveStreams = [...userStreams, ...mockStreams];
            isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() => isLoading = false);
        }
      }
    } catch (e) {
      // If API fails, use mock data with images
      if (mounted) {
        setState(() {
          events = [
            {
              'title': 'SSMB 29 (Rajamouli)',
              'event': 'GLOBAL GLIMPSE REVEAL',
              'dateLocation': 'Jan 08 \u2022 Tokyo / Online',
              'imageUrl': 'https://picsum.photos/seed/ssmb29/400/600',
              'color': '4278255615',
              'statusColor': '4278255615',
            },
            {
              'title': 'Vishwambhara',
              'event': 'MASS RELEASE DAY',
              'dateLocation': 'Jan 10 \u2022 Worldwide',
              'imageUrl': 'https://picsum.photos/seed/vishwambhara/400/600',
              'color': '4294953728',
              'statusColor': '4294953728',
            },
            {
              'title': 'Pushpa 2 Premiere',
              'event': 'RED CARPET EVENT',
              'dateLocation': 'Jan 15 \u2022 Hyderabad',
              'imageUrl': 'https://picsum.photos/seed/pushpa2/400/600',
              'color': '4294961664',
              'statusColor': '4294961664',
            },
          ];
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
      );
    }

    return RefreshIndicator(
      onRefresh: fetchHubData,
      color: const Color(0xFF00F0FF),
      backgroundColor: Colors.black,
      child: Scrollbar(
        thumbVisibility: true,
        radius: const Radius.circular(10),
        child: CustomScrollView(
          primary: false,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. HEADER
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF00F0FF).withValues(alpha: 0.15),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "VIRTUAL",
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        color: Colors.white54,
                        letterSpacing: 4,
                      ),
                    ),
                    Text(
                      "CINEMA POINT",
                      style: GoogleFonts.outfit(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 1.5 LIVE STREAMS SECTION — hidden in Beta
            if (!AppConfig.isBeta && liveStreams.isNotEmpty)
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Row(
                        children: [
                          const Icon(Icons.sensors, color: Color(0xFFFF0055)),
                          const SizedBox(width: 8),
                          Text(
                            "LIVE NOW",
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const Spacer(),
                          const PulsingLiveBadge(),
                        ],
                      ),
                    ),

                    // Go Live button — only for certified creators, hidden in Beta
                    if (!AppConfig.isBeta &&
                        (_accountType == 'Production House' ||
                        _accountType == 'Event Manager' ||
                        _accountType == 'Certified User'))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 15),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const GoLiveScreen(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.videocam_rounded, size: 18),
                            label: Text(
                              'Go Live',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF0055),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 15),

                    // LIVE NOW section — hidden in Beta
                    if (!AppConfig.isBeta)
                      SizedBox(
                        height: 250,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: liveStreams.length,
                          itemBuilder: (context, index) {
                            final stream = liveStreams[index];
                            return _LiveStreamCard(stream: stream);
                          },
                        ),
                      ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),

            // 2. TRENDING TITLE
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department,
                      color: Colors.amber,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "TRENDING NOW",
                      style: GoogleFonts.outfit(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    ScaleTap(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MyTicketsScreen(),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF00F0FF), Color(0xFF0099BB)],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.confirmation_number_rounded,
                              color: Colors.black,
                              size: 14,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              "MY TICKETS",
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Colors.black,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 3. CAROUSEL
            SliverToBoxAdapter(
              child: showing.isEmpty
                  ? const Center(
                      child: Text(
                        "No movies showing",
                        style: TextStyle(color: Colors.white54),
                      ),
                    )
                  : Stack(
                      children: [
                        // Dynamic background glow (backside of the cards)
                        Positioned.fill(
                          child: AnimatedBuilder(
                            animation: _pageController,
                            builder: (context, child) {
                              double page = 0;
                              if (_pageController.hasClients && _pageController.position.haveDimensions) {
                                page = _pageController.page ?? 0;
                              }
                              
                              final List<Color> indexColors = [
                                const Color(0xFF10F9C5), // Cyberpunk Neo-Mint
                                const Color(0xFFFFD166), // Cyberpunk Gold
                                const Color(0xFFFF9E00), // Amber Coral
                                const Color(0xFF7209B7), // Deep Violet
                                const Color(0xFF3F37C9), // Electric Indigo
                                const Color(0xFF4CC9F0), // Sky Cyan Glow
                              ];
                              
                              final int floor = page.floor();
                              final int ceil = page.ceil();
                              final double fraction = page - floor;
                              
                              final Color color1 = indexColors[floor % indexColors.length];
                              final Color color2 = indexColors[ceil % indexColors.length];
                              
                              final Color blendedColor = Color.lerp(color1, color2, fraction) ?? color1;
                              
                              return Container(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    center: Alignment.center,
                                    radius: 1.2,
                                    colors: [
                                      blendedColor.withValues(alpha: 0.15),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Column(
                          children: [
                            SizedBox(
                              height: 380,
                              child: PageView.builder(
                                controller: _pageController,
                                itemCount: showing.length,
                                itemBuilder: (context, index) {
                                  final item = showing[index];
                                  final Color statusColor = () {
                                    try {
                                      return Color(int.parse(item['statusColor']));
                                    } catch (e) {
                                      return Colors.amber;
                                    }
                                  }();
                                  final List<Color> indexColors = [
                                    const Color(0xFF10F9C5), // Cyberpunk Neo-Mint
                                    const Color(0xFFFFD166), // Cyberpunk Gold
                                    const Color(0xFFFF9E00), // Amber Coral
                                    const Color(0xFF7209B7), // Deep Violet
                                    const Color(0xFF3F37C9), // Electric Indigo
                                    const Color(0xFF4CC9F0), // Sky Cyan Glow
                                  ];
                                  final Color cardColor = indexColors[index % indexColors.length];

                                  return AnimatedBuilder(
                                    animation: _pageController,
                                    builder: (context, child) {
                                      double value = 0;
                                      if (_pageController.hasClients && _pageController.position.haveDimensions) {
                                        value = index - (_pageController.page ?? 0);
                                        value = (1 - (value.abs() * 0.3)).clamp(
                                          0.0,
                                          1.0,
                                        );
                                      } else {
                                        value = index == 0 ? 1.0 : 0.7;
                                      }

                                      return Center(
                                        child: SizedBox(
                                          height: Curves.easeOut.transform(value) * 380,
                                          width: Curves.easeOut.transform(value) * 280,
                                          child: GestureDetector(
                                            onTap: () {
                                              Map movieData = {
                                                "movieTitle": item['title'],
                                                "posterUrl": item['imageUrl'],
                                                "videoUrl": item['videoUrl'],
                                                "rating": item['rating'] ?? 4.5,
                                                "genre": item['genre'] ?? "Trending",
                                                "synopsis":
                                                    item['synopsis'] ??
                                                    "No synopsis available yet.",
                                                "budget": item['budget'] ?? "N/A",
                                                "boxOffice": item['boxOffice'] ?? "N/A",
                                                "runtime": item['runtime'] ?? "2h 30m",
                                                "cast": item['cast'] ?? [],
                                              };
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (c) =>
                                                      CinematicDetailsScreen(
                                                        movie: movieData,
                                                        heroTag: item['title'],
                                                      ),
                                                ),
                                              );
                                            },
                                            child: _CarouselCard(
                                              item: item,
                                              statusColor: statusColor,
                                              cardColor: cardColor,
                                              scaleValue: value,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 35),
                          ],
                        ),
                      ],
                    ),
            ),

            // 4. LIVE EVENTS TITLE
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 30, 20, 15),
                child: Row(
                  children: [
                    const Icon(Icons.event, color: Color(0xFFFF0055)),
                    const SizedBox(width: 8),
                    Text(
                      "LIVE EVENTS",
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 5. EVENTS LIST
            if (events.isEmpty)
              const SliverToBoxAdapter(
                child: Center(
                  child: Text(
                    "No events scheduled",
                    style: TextStyle(color: Colors.white24),
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: Container(
                  height: 320,
                  margin: const EdgeInsets.only(bottom: 20),
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: events.length,
                    itemBuilder: (context, index) {
                      final e = events[index];
                      return _HorizontalEventCard(
                        title: e['title'],
                        event: e['event'],
                        date: e['dateLocation'],
                        color: Color(int.parse(e['color'])),
                        imageUrl: e['imageUrl'],
                      );
                    },
                  ),
                ),
              ),

            // BOTTOM PADDING
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }
}

class _CarouselCard extends StatelessWidget {
  final Map item;
  final Color statusColor;
  final Color cardColor;
  final double scaleValue;

  const _CarouselCard({
    required this.item,
    required this.statusColor,
    required this.cardColor,
    required this.scaleValue,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: cardColor.withValues(alpha: 0.45 * scaleValue),
            blurRadius: 25,
            spreadRadius: 3,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Poster Image
            RepaintBoundary(
              child: CachedNetworkImage(
                imageUrl: item['imageUrl'] ?? '',
                fit: BoxFit.cover,
                placeholder: (c, u) => Container(color: Colors.grey[900]),
                errorWidget: (c, u, e) => Container(
                  color: Colors.grey[900],
                  child: const Icon(Icons.broken_image, color: Colors.grey),
                ),
              ),
            ),

            // 2. Dark gradient overlay for text readability
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.85),
                    ],
                    stops: const [0.55, 1.0],
                  ),
                ),
              ),
            ),

            // 3. Badges and Title
            Positioned(
              bottom: 16,
              left: 14,
              right: 14,
              child: IgnorePointer(
                child: Opacity(
                  opacity: scaleValue > 0.8 ? 1.0 : 0.0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text(
                        item['title'] ?? '',
                        style: GoogleFonts.outfit(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      // Status badge row
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              (item['status'] ?? 'NOW SHOWING').toString().toUpperCase(),
                              style: const TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HorizontalEventCard extends StatelessWidget {
  final String title, event, date, imageUrl;
  final Color color;

  const _HorizontalEventCard({
    required this.title,
    required this.event,
    required this.date,
    required this.color,
    required this.imageUrl,
  });

  Future<void> _launchShreyasEvents(BuildContext context) async {
    final Uri url = Uri.parse('https://www.shreyasgroup.net/event');
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw Exception('Could not launch URL');
      }
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not open Shreyas Events website'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _launchShreyasEvents(context),
      child: Container(
        width: 240,
        margin: const EdgeInsets.only(right: 24, bottom: 15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.35),
              blurRadius: 24,
              spreadRadius: -2,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            children: [
              // 1. FULL BACKGROUND IMAGE
              Positioned.fill(
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    color: const Color(0xFF12121A),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF00F0FF),
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                  errorWidget: (context, url, error) {
                    debugPrint('Event image error: $error');
                    return Container(
                      color: const Color(0xFF12121A),
                      child: Icon(
                        Icons.event,
                        color: color.withValues(alpha: 0.3),
                        size: 60,
                      ),
                    );
                  },
                ),
              ),

              // 2. GRADIENT OVERLAY FOR TEXT READABILITY
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.3),
                        Colors.black.withValues(alpha: 0.7),
                        Colors.black.withValues(alpha: 0.95),
                      ],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),

              // 3. GRADIENT BORDER
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      width: 2,
                      color: color.withValues(alpha: 0.4),
                    ),
                  ),
                ),
              ),

              // 4. LIVE BADGE
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: color.withValues(alpha: 0.7),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.5),
                        blurRadius: 12,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: color,
                              blurRadius: 6,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "LIVE",
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 5. CONTENT AT BOTTOM
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Event Type Label
                      Text(
                        event.toUpperCase(),
                        style: GoogleFonts.outfit(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Event Title
                      Text(
                        title,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),

                      // Date/Location with Icon
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 13,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              date,
                              style: GoogleFonts.outfit(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // BOOK NOW BUTTON
                      Container(
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              color.withValues(alpha: 0.8),
                              color.withValues(alpha: 0.6),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: color.withValues(alpha: 0.5),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _launchShreyasEvents(context),
                            borderRadius: BorderRadius.circular(16),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.confirmation_number_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'BOOK NOW',
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.arrow_forward,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ],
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
      ),
    );
  }
}

class _LiveStreamCard extends StatelessWidget {
  final Map stream;

  const _LiveStreamCard({required this.stream});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (stream['isLiveUserStream'] == true) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => LiveStreamViewerScreen(
                streamId: stream['id'],
                title: stream['title'],
                host: stream['host'],
                hostAvatar: stream['hostAvatar'],
              ),
            ),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => LiveVideoPlayerScreen(stream: stream),
            ),
          );
        }
      },
      child: Container(
        width: 280,
        margin: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: const Color(0xFF1A1A24),
          border: Border.all(
            color: const Color(0xFFFF0055).withValues(alpha: 0.3),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF0055).withValues(alpha: 0.1),
              blurRadius: 15,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail with LIVE and Viewers badges
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child: CachedNetworkImage(
                    imageUrl: stream['thumbnailUrl'],
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (c, u) =>
                        Container(height: 150, color: Colors.grey[900]),
                    errorWidget: (c, u, e) =>
                        Container(height: 150, color: Colors.grey[900]),
                  ),
                ),
                // Play button overlay
                Positioned.fill(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.8),
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
                // LIVE Badge
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF0055),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.sensors, color: Colors.white, size: 12),
                        SizedBox(width: 4),
                        Text(
                          "LIVE",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Viewers Badge
                Positioned(
                  bottom: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.visibility,
                          color: Colors.white70,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          stream['viewers'],
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Info Section
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundImage: CachedNetworkImageProvider(
                      stream['hostAvatar'],
                    ),
                    backgroundColor: Colors.grey[800],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stream['title'],
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          stream['host'],
                          style: GoogleFonts.outfit(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.thumb_up_alt_rounded,
                              color: Color(0xFFFF4D8B),
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              stream['likes'],
                              style: GoogleFonts.sourceCodePro(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Icon(
                              Icons.chat_bubble_rounded,
                              color: Color(0xFF00F0FF),
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              stream['comments'],
                              style: GoogleFonts.sourceCodePro(
                                color: Colors.white70,
                                fontSize: 11,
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
          ],
        ),
      ),
    );
  }
}

// --- SIDE MENU DRAWER ---
class SideMenuDrawer extends StatefulWidget {
  const SideMenuDrawer({super.key});

  @override
  State<SideMenuDrawer> createState() => _SideMenuDrawerState();
}

class _SideMenuDrawerState extends State<SideMenuDrawer> {
  // User identity
  String _name = '';
  String _handle = '';
  String _avatarUrl = '';
  String _bio = '';
  bool _isVerified = false;

  // Stats (fetched from API)
  int _postsCount = 0;
  int _bookmarksCount = 0;
  int _followingCount = 0;
  bool _statsLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  // Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬ Load user identity from SharedPreferences Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
  Future<void> _loadUser() async {
    final name = await CacheUtility.getProfileValue('name') ?? 'CineUser';
    final handle = await CacheUtility.getProfileValue('handle') ?? '@cineuser';
    final avatar = await CacheUtility.getProfileValue('avatar') ?? '';
    final bio = await CacheUtility.getProfileValue('bio') ?? '';
    final verified = await CacheUtility.isUserVerified();

    if (mounted) {
      setState(() {
        _name = name;
        _handle = handle;
        _avatarUrl = avatar;
        _bio = bio;
        _isVerified = verified;
      });
    }

    // Then fetch fresh data + stats from backend
    _fetchProfileAndStats(handle);
  }

  Future<void> _fetchProfileAndStats(String handle) async {
    try {
      final results = await Future.wait([
        http
            .get(Uri.parse('${AppConstants.me}/$handle'))
            .timeout(const Duration(seconds: 6)),
        http
            .get(Uri.parse(AppConstants.posts))
            .timeout(const Duration(seconds: 6)),
        http
            .get(Uri.parse('$baseUrl/api/users/$handle/following'))
            .timeout(const Duration(seconds: 6)),
      ]);

      // Profile
      if (results[0].statusCode == 200) {
        final data = json.decode(results[0].body);
        if (mounted) {
          setState(() {
            _name = data['name'] ?? _name;
            _handle = data['handle'] ?? _handle;
            _avatarUrl = data['avatar'] ?? _avatarUrl;
            _bio = data['bio'] ?? _bio;
            _isVerified = data['isVerified'] ?? _isVerified;
          });
          // Keep cache in sync
          await CacheUtility.saveProfileData({
            'name': _name,
            'handle': _handle,
            'avatar': _avatarUrl,
            'bio': _bio,
          });
        }
      }

      // Posts Ã¢â€ â€™ count mine
      if (results[1].statusCode == 200) {
        final List posts = json.decode(results[1].body);
        final mine = posts
            .where((p) => p['userHandle'] == handle || p['user'] == handle)
            .length;
        final bmk = posts.where((p) {
          final bb = p['bookmarkedBy'] as List? ?? [];
          return bb.contains(handle);
        }).length;
        if (mounted) {
          setState(() {
            _postsCount = mine;
            _bookmarksCount = bmk;
          });
        }
      }

      // Following
      if (results[2].statusCode == 200) {
        final data = json.decode(results[2].body);
        final List following = data['following'] ?? [];
        if (mounted) {
          setState(() {
            _followingCount = following.length;
          });
        }
      }
    } catch (e) {
      debugPrint('Drawer stats error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _statsLoading = false;
        });
      }
    }
  }

  // Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬ Logout Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
  Future<void> _logout(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await HttpCacheService.clearCache();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text('Logged out successfully', style: GoogleFonts.outfit()),
        backgroundColor: const Color(0xFFFF0055),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬ Navigate helpers Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬Ã¢â€â‚¬
  void _go(BuildContext context, Widget page) {
    Navigator.pop(context);
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  void _showSheet(BuildContext context, Widget sheet) {
    Navigator.pop(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => sheet,
    );
  }

  void _comingSoon(BuildContext ctx) => ScaffoldMessenger.of(ctx).showSnackBar(
    SnackBar(
      content: Text('Coming soon!', style: GoogleFonts.outfit()),
      backgroundColor: const Color(0xFF1A1A2E),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  void _confirmDelete(BuildContext ctx) => showDialog(
    context: ctx,
    builder: (_) => AlertDialog(
      backgroundColor: const Color(0xFF0F0F1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Delete Account',
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Text(
        'This action is irreversible. All your posts, reviews and data will be permanently deleted.',
        style: GoogleFonts.outfit(color: Colors.white60, fontSize: 14),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            'Cancel',
            style: GoogleFonts.outfit(color: Colors.white54),
          ),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            _comingSoon(ctx);
          },
          child: Text('Delete', style: GoogleFonts.outfit(color: Colors.red)),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final menuItems = [
      _DrawerItem(
        icon: Icons.person_rounded,
        label: 'Profile',
        gradient: [CineColors.accentIce, const Color(0xFF006EFF)],
        onTap: () => _go(
          context,
          Scaffold(
            backgroundColor: CineColors.bgVoid,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              iconTheme: const IconThemeData(color: Colors.white),
              title: Text('PROFILE', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            body: const ProfileScreen(),
          ),
        ),
      ),
      _DrawerItem(
        icon: Icons.smart_toy_rounded,
        label: 'Guess the Movie',
        gradient: [CineColors.accentStar, CineColors.accentEmber],
        onTap: () => _go(
          context,
          Scaffold(backgroundColor: CineColors.bgVoid, body: const GuessMovieGameScreen()),
        ),
      ),
      _DrawerItem(
        icon: Icons.donut_large_rounded,
        label: 'Statistics',
        gradient: [CineColors.accentNebula, CineColors.accentIce],
        onTap: () => _showSheet(context, const AnalyticsSheet()),
      ),
      _DrawerItem(
        icon: Icons.rate_review_rounded,
        label: 'Write a Review',
        gradient: [CineColors.accentEmber, CineColors.accentCoral],
        onTap: () => _go(
          context,
          const AddReviewScreen(),
        ),
      ),
      _DrawerItem(
        icon: Icons.manage_accounts_rounded,
        label: 'Account',
        gradient: [const Color(0xFF9D00FF), const Color(0xFFFF00FF)],
        children: [
          _DrawerSubItem(
            label: 'Personal Information',
            onTap: () => _go(
              context,
              const SimplePage(
                title: 'Personal Info',
                content:
                    'Update your email, phone number, and personal details.',
              ),
            ),
          ),
          _DrawerSubItem(
            label: 'Password & Security',
            onTap: () => _go(context, const AccountSecuritySettingsScreen()),
          ),
          _DrawerSubItem(
            label: 'Verification Request',
            onTap: () => _go(
              context,
              const SimplePage(
                title: 'Verification',
                content: 'Apply for the coveted Platinum verification badge.',
              ),
            ),
          ),
          _DrawerSubItem(
            label: 'Deactivation & Deletion',
            onTap: () => _confirmDelete(context),
          ),
        ],
      ),
      _DrawerItem(
        icon: Icons.shield_rounded,
        label: 'Privacy & Safety',
        gradient: [const Color(0xFFFF0055), const Color(0xFFFF6B9D)],
        children: [
          _DrawerSubItem(
            label: 'Private Account',
            onTap: () => _go(context, const PrivacySafetySettingsScreen()),
          ),
          _DrawerSubItem(
            label: 'Blocked Users',
            onTap: () => _go(context, const PrivacySafetySettingsScreen()),
          ),
          _DrawerSubItem(
            label: 'Story Privacy',
            onTap: () => _go(context, const PrivacySafetySettingsScreen()),
          ),
          _DrawerSubItem(
            label: 'Mentions & Tags',
            onTap: () => _go(context, const PrivacySafetySettingsScreen()),
          ),
        ],
      ),
      _DrawerItem(
        icon: Icons.notifications_rounded,
        label: 'Notifications',
        gradient: [const Color(0xFFFFD700), const Color(0xFFFF8C00)],
        children: [
          _DrawerSubItem(
            label: 'Push Notifications',
            onTap: () => _go(context, const NotificationSettingsScreen()),
          ),
          _DrawerSubItem(
            label: 'Email Notifications',
            onTap: () => _go(context, const NotificationSettingsScreen()),
          ),
          _DrawerSubItem(
            label: 'Quiet Mode',
            onTap: () => _go(context, const NotificationSettingsScreen()),
          ),
        ],
      ),
      _DrawerItem(
        icon: Icons.display_settings_rounded,
        label: 'Content & Display',
        gradient: [const Color(0xFF00F0FF), const Color(0xFF00C896)],
        children: [
          _DrawerSubItem(
            label: 'Theme, Auto-play & Display',
            onTap: () => _go(context, const ContentDisplaySettingsScreen()),
          ),
          _DrawerSubItem(
            label: 'Data Saver',
            onTap: () => _go(context, const ContentDisplaySettingsScreen()),
          ),
          _DrawerSubItem(
            label: 'Language',
            onTap: () => _go(context, const ContentDisplaySettingsScreen()),
          ),
        ],
      ),
      _DrawerItem(
        icon: Icons.help_rounded,
        label: 'Help & About',
        gradient: [const Color(0xFF4facfe), const Color(0xFF00f2fe)],
        children: [
          _DrawerSubItem(
            label: 'Help Center',
            onTap: () => _go(
              context,
              const SimplePage(
                title: 'Help Center',
                content: 'Need assistance? Email support@cinesocial.com.',
              ),
            ),
          ),
          _DrawerSubItem(
            label: 'Report a Problem',
            onTap: () => _go(
              context,
              const SimplePage(
                title: 'Report Problem',
                content:
                    'Shake your phone to report a bug, or contact us directly.',
              ),
            ),
          ),
          _DrawerSubItem(
            label: 'Terms of Service',
            onTap: () => _go(
              context,
              const SimplePage(
                title: 'Terms of Service',
                content:
                    'By using CineSocial, you agree to our community guidelines.',
              ),
            ),
          ),
          _DrawerSubItem(
            label: 'Privacy Policy',
            onTap: () => _go(
              context,
              const SimplePage(
                title: 'Privacy Policy',
                content:
                    'We protect your data and never sell it to third parties.',
              ),
            ),
          ),
        ],
      ),
    ];

    return Drawer(
      backgroundColor: Colors.transparent,
      width: 300,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              CineColors.bgDepth,
              CineColors.bgVoid,
            ],
          ),
          border: Border(
            right: BorderSide(color: CineColors.accentNebula.withValues(alpha: 0.15), width: 1),
          ),
        ),
        child: Column(
          children: [
            _buildHeader(context),
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 0),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    CineColors.accentEmber,
                    CineColors.accentNebula,
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                itemCount: menuItems.length,
                itemBuilder: (ctx, i) => _buildMenuTile(ctx, menuItems[i]),
              ),
            ),
            // Logout button
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  colors: [
                    CineColors.accentCoral.withValues(alpha: 0.15),
                    CineColors.accentCoral.withValues(alpha: 0.05),
                  ],
                ),
                border: Border.all(
                  color: CineColors.accentCoral.withValues(alpha: 0.4),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: CineColors.accentCoral.withValues(alpha: 0.12),
                    blurRadius: 16,
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _logout(context),
                  splashColor: CineColors.accentCoral.withValues(alpha: 0.15),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: CineColors.accentCoral.withValues(alpha: 0.12),
                            border: Border.all(color: CineColors.accentCoral.withValues(alpha: 0.3), width: 1),
                          ),
                          child: const Icon(Icons.logout_rounded, color: CineColors.accentCoral, size: 18),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          'Log Out',
                          style: GoogleFonts.outfit(
                            color: CineColors.accentCoral,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.arrow_forward_ios_rounded, color: CineColors.accentCoral, size: 14),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'v1.0.0  â€¢  CineSocial',
                style: GoogleFonts.outfit(
                  color: Colors.white24,
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final imageProvider = CacheUtility.getAvatarProvider(
      _avatarUrl.isNotEmpty ? _avatarUrl : null,
    );

    return GestureDetector(
      onTap: () => _go(
        context,
        Scaffold(
          backgroundColor: CineColors.bgVoid,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            iconTheme: const IconThemeData(color: Colors.white),
            title: Text('PROFILE', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
          body: const ProfileScreen(),
        ),
      ),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 24,
          left: 22,
          right: 22,
          bottom: 22,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              CineColors.accentNebula.withValues(alpha: 0.25),
              CineColors.bgDepth,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Brand pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [CineColors.accentEmber, CineColors.accentNebula],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: CineColors.accentNebula.withValues(alpha: 0.35),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: Text(
                'CINESOCIAL',
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Avatar with glow
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: CineColors.accentNebula.withValues(alpha: 0.5),
                        blurRadius: 24,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [CineColors.accentEmber, CineColors.accentNebula, CineColors.accentIce],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: ClipOval(
                    child: Image(
                      image: imageProvider,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => CachedNetworkImage(
                        imageUrl: 'https://i.pravatar.cc/150?img=12',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [CineColors.accentIce, CineColors.accentNebula],
                      ),
                      border: Border.all(color: CineColors.bgDepth, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: CineColors.accentIce.withValues(alpha: 0.5),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Name + verified
            Row(
              children: [
                Expanded(
                  child: Text(
                    _name.isEmpty ? 'Loading...' : _name,
                    style: GoogleFonts.outfit(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (_isVerified)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: CineColors.accentIce.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.verified_rounded, color: CineColors.accentIce, size: 14),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              _handle,
              style: GoogleFonts.outfit(
                color: CineColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 10),

            // Level badge
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [CineColors.accentStar, CineColors.accentEmber],
                    ),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: CineColors.accentStar.withValues(alpha: 0.4),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, color: Colors.white, size: 11),
                      const SizedBox(width: 4),
                      Text(
                        'PLATINUM',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'CineCinephile',
                  style: GoogleFonts.outfit(
                    color: CineColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Stats
            _statsLoading
                ? Row(children: List.generate(3, (_) => _shimmerChip()))
                : Row(
                    children: [
                      _statChip(_postsCount.toString(), 'Posts'),
                      const SizedBox(width: 16),
                      _statChip(_bookmarksCount.toString(), 'Saved'),
                      const SizedBox(width: 16),
                      _statChip(_followingCount.toString(), 'Following'),
                    ],
                  ),
          ],
        ),
      ),
    );
  }

  Widget _statChip(String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: GoogleFonts.outfit(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
      ),
      Text(
        label,
        style: GoogleFonts.outfit(color: CineColors.textMuted, fontSize: 10),
      ),
    ],
  );

  Widget _shimmerChip() => Padding(
    padding: const EdgeInsets.only(right: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(width: 28, height: 16, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(4))),
        const SizedBox(height: 4),
        Container(width: 40, height: 10, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(4))),
      ],
    ),
  );

  Widget _buildMenuTile(BuildContext ctx, _DrawerItem item) {
    final bool hasChildren = item.children != null && item.children!.isNotEmpty;

    final headerChild = Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              colors: item.gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: item.gradient.first.withValues(alpha: 0.4),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(item.icon, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            item.label,
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (!hasChildren)
          Icon(Icons.chevron_right_rounded, color: CineColors.textDim, size: 20),
      ],
    );

    if (hasChildren) {
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: CineColors.glassFill,
          border: Border.all(color: CineColors.glassBorder, width: 1),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
            splashColor: item.gradient.first.withValues(alpha: 0.15),
            highlightColor: item.gradient.first.withValues(alpha: 0.08),
          ),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            childrenPadding: const EdgeInsets.only(bottom: 8),
            iconColor: Colors.white,
            collapsedIconColor: CineColors.textMuted,
            title: headerChild,
            children: item.children!.map((subItem) {
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: subItem.onTap,
                  splashColor: item.gradient.first.withValues(alpha: 0.15),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: item.gradient.first.withValues(alpha: 0.6),
                          width: 2,
                        ),
                      ),
                    ),
                    margin: const EdgeInsets.only(left: 34, right: 14, bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            subItem.label,
                            style: GoogleFonts.outfit(
                              color: CineColors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded, color: CineColors.textDim, size: 11),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: CineColors.glassFill,
        border: Border.all(color: CineColors.glassBorder, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: item.onTap,
          splashColor: item.gradient.first.withValues(alpha: 0.15),
          highlightColor: item.gradient.first.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: headerChild,
          ),
        ),
      ),
    );
  }
}

// â”€â”€ Helper data classes â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _DrawerItem {
  final IconData icon;
  final String label;
  final List<Color> gradient;
  final VoidCallback? onTap;
  final List<_DrawerSubItem>? children;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.gradient,
    this.onTap,
    this.children,
  });
}

class _DrawerSubItem {
  final String label;
  final VoidCallback onTap;

  const _DrawerSubItem({required this.label, required this.onTap});
}

// â”€â”€ Settings Page â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _SettingsPage extends StatefulWidget {
  const _SettingsPage();
  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage> {
  bool _notificationsOn = true;
  bool _darkMode = true;
  bool _autoPlay = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050510),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'SETTINGS',
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _sectionLabel('Preferences'),
          _toggleTile(
            icon: Icons.notifications_rounded,
            iconColor: const Color(0xFFFFD700),
            label: 'Push Notifications',
            sublabel: 'Alerts for likes, comments & more',
            value: _notificationsOn,
            onChanged: (v) => setState(() => _notificationsOn = v),
          ),
          _toggleTile(
            icon: Icons.dark_mode_rounded,
            iconColor: const Color(0xFF9D00FF),
            label: 'Dark Mode',
            sublabel: 'Switch between light and dark themes',
            value: _darkMode,
            onChanged: (v) => setState(() => _darkMode = v),
          ),
          _toggleTile(
            icon: Icons.play_circle_rounded,
            iconColor: const Color(0xFF00C896),
            label: 'Auto-play Trailers',
            sublabel: 'Automatically play trailers in feed',
            value: _autoPlay,
            onChanged: (v) => setState(() => _autoPlay = v),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Text(
      text.toUpperCase(),
      style: GoogleFonts.outfit(
        color: Colors.white38,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.5,
      ),
    ),
  );

  Widget _toggleTile({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String sublabel,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: Colors.white.withValues(alpha: 0.05),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: iconColor.withValues(alpha: 0.15),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                sublabel,
                style: GoogleFonts.outfit(color: Colors.white38, fontSize: 11),
              ),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
          activeThumbColor: const Color(0xFF00F0FF),
          activeTrackColor: const Color(0xFF00F0FF).withValues(alpha: 0.3),
        ),
      ],
    ),
  );
}

// --- GENERIC SIMPLE PAGE ---

class SimplePage extends StatelessWidget {
  final String title;
  final String content;

  const SimplePage({
    super.key,
    required this.title,
    this.content = "Content coming soon...",
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050510),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          title.toUpperCase(),
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(30.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Icon(
                  Icons.settings_suggest_outlined, // Generic icon
                  size: 80,
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.5),
                ),
              ),
              const SizedBox(height: 30),
              Text(
                content,
                style: GoogleFonts.outfit(
                  color: Colors.white70,
                  fontSize: 16,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
