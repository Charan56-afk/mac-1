import 'dart:async';
import 'dart:convert';
import 'dart:ui' show ImageFilter;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:pinput/pinput.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/features/auth/profile_setup_screen.dart';

class _Actor {
  final String name;
  final String tag;
  final String imageUrl;
  final Color accent;
  const _Actor(this.name, this.tag, this.imageUrl, this.accent);
}

const _row1Actors = [
  _Actor('Jr NTR', 'YOUNG TIGER', 'assets/actors/jr_ntr.jpg', Color(0xFF1ABC9C)),
  _Actor('Pawan Kalyan', 'POWER STAR', 'assets/actors/pawan_kalyan.jpg', Color(0xFF9B59B6)),
  _Actor('Chiranjeevi', 'MEGA STAR', 'assets/actors/chiranjeevi.jpg', Color(0xFF2980B9)),
  _Actor('Prabhas', 'REBEL STAR', 'assets/actors/prabhas.jpg', Color(0xFFE67E22)),
  _Actor('Allu Arjun', 'ICON STAR', 'assets/actors/allu_arjun.jpg', Color(0xFFFF6B35)),
  _Actor('Mahesh Babu', 'SUPER STAR', 'assets/actors/mahesh_babu.jpg', Color(0xFFFFD700)),
  _Actor('Ram Charan', 'MEGA POWER', 'assets/actors/ram_charan.jpg', Color(0xFFE74C3C)),
  _Actor('Nani', 'NATURAL STAR', 'assets/actors/nani.png', Color(0xFF16A085)),
];

const _row2Actors = [
  _Actor('Samantha', 'QUEEN', 'assets/actors/samantha.jpg', Color(0xFFE91E63)),
  _Actor('Rashmika', 'NATIONAL CRUSH', 'assets/actors/rashmika.jpg', Color(0xFFFF6B35)),
  _Actor('Pooja Hegde', 'RADHE SHYAM', 'assets/actors/pooja_hegde.jpg', Color(0xFF9C27B0)),
  _Actor('Keerthy Suresh', 'MAHANATI', 'assets/actors/keerthy_suresh.jpg', Color(0xFFE74C3C)),
  _Actor('Anushka Shetty', 'SWEETY', 'assets/actors/anushka_shetty.jpg', Color(0xFFD4AC0D)),
  _Actor('Kajal Aggarwal', 'CHANDAMAMA', 'assets/actors/kajal_aggarwal.jpg', Color(0xFF1ABC9C)),
];

const _row3Actors = [
  _Actor('Trivikram', 'DIALOGUE KING', 'assets/actors/trivikram.jpg', Color(0xFFFF6B35)),
  _Actor('Koratala Siva', 'MASS STORY', 'assets/actors/koratala_siva.jpg', Color(0xFFE74C3C)),
  _Actor('Puri Jagannadh', 'POKIRI', 'assets/actors/puri_jagannadh.jpg', Color(0xFF8E44AD)),
  _Actor('Vamshi Paidipally', 'MAHARSHI', 'assets/actors/vamshi_paidipally.jpg', Color(0xFFD4AC0D)),
  _Actor('S.S. Rajamouli', 'BAAHUBALI', 'assets/actors/rajamouli.jpg', Color(0xFF1ABC9C)),
  _Actor('Sukumar', 'PUSHPA 2', 'assets/actors/sukumar.jpg', Color(0xFF2980B9)),
];

enum _AuthTab { signup, login }
enum _SignupStep { details, otp, password }

class LoginScreen extends StatefulWidget {
  final String loginUrl;
  const LoginScreen({super.key, this.loginUrl = ''});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  _AuthTab _tab = _AuthTab.signup;
  _SignupStep _step = _SignupStep.details;

  final _lEmail = TextEditingController();
  final _lPass = TextEditingController();
  final _sName = TextEditingController();
  final _sEmail = TextEditingController();
  final _sPhone = TextEditingController();
  final _otp = TextEditingController();
  final _pass = TextEditingController();
  final _cpass = TextEditingController();

  final _lKey = GlobalKey<FormState>();
  final _sKey = GlobalKey<FormState>();

  final _sc1 = ScrollController();
  final _sc2 = ScrollController();
  final _sc3 = ScrollController();

  bool _loginPassVisible = false;
  bool _passVisible = false;
  bool _confirmPassVisible = false;
  bool _loading = false;
  String _err = '';

  @override
  void initState() {
    super.initState();
    _autoScroll(_sc1, forward: true, seconds: 80);
    _autoScroll(_sc2, forward: false, seconds: 65);
    _autoScroll(_sc3, forward: true, seconds: 75);
  }

  void _autoScroll(ScrollController sc,
      {required bool forward, required int seconds}) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      while (mounted) {
        if (!sc.hasClients) {
          await Future.delayed(const Duration(milliseconds: 200));
          continue;
        }
        final maxExtent = sc.position.maxScrollExtent;
        if (maxExtent <= 0) {
          await Future.delayed(const Duration(milliseconds: 300));
          continue;
        }
        if (forward) {
          await sc.animateTo(
            maxExtent,
            duration: Duration(seconds: seconds),
            curve: Curves.linear,
          );
          if (sc.hasClients) sc.jumpTo(0);
        } else {
          await sc.animateTo(
            0,
            duration: Duration(seconds: seconds),
            curve: Curves.linear,
          );
          if (sc.hasClients) sc.jumpTo(maxExtent);
        }
      }
    });
  }

  @override
  void dispose() {
    _lEmail.dispose();
    _lPass.dispose();
    _sName.dispose();
    _sEmail.dispose();
    _sPhone.dispose();
    _otp.dispose();
    _pass.dispose();
    _cpass.dispose();
    _sc1.dispose();
    _sc2.dispose();
    _sc3.dispose();
    super.dispose();
  }

  // ── Auth Calls ─────────────────────────────────────────────────────────────

  Future<void> _login() async {
    if (!_lKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/api/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': _lEmail.text.trim().toLowerCase(),
              'password': _lPass.text,
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final d = jsonDecode(r.body);
        await _navigateAfterAuth(
          name: d['name'] ?? '',
          email: _lEmail.text.trim().toLowerCase(),
          userId: d['userId'] ?? '',
          profileComplete: d['profileComplete'] ?? true,
          avatar: d['avatar'] ?? '',
        );
      } else {
        setState(() {
          _err = (jsonDecode(r.body)['error'] ?? 'Invalid email or password')
              as String;
        });
      }
    } catch (e) {
      debugPrint('Login error: $e');
      setState(() => _err = 'Connection error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendOtp() async {
    if (!_sKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/api/auth/send-otp'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'name': _sName.text.trim(),
              'email': _sEmail.text.trim().toLowerCase(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        setState(() => _step = _SignupStep.otp);
      } else {
        setState(() {
          _err = (jsonDecode(r.body)['error'] ?? 'Failed to send OTP') as String;
        });
      }
    } catch (e) {
      debugPrint('Login error: $e');
      setState(() => _err = 'Connection error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (_otp.text.length < 6) {
      setState(() => _err = 'Enter the 6-digit OTP');
      return;
    }
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/api/auth/verify-otp'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': _sEmail.text.trim().toLowerCase(),
              'otp': _otp.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        setState(() => _step = _SignupStep.password);
      } else {
        setState(() {
          _err = (jsonDecode(r.body)['error'] ?? 'Invalid OTP') as String;
        });
      }
    } catch (_) {
      setState(() => _err = 'Verification failed.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setPass() async {
    if (_pass.text.length < 6) {
      setState(() => _err = 'Min 6 characters');
      return;
    }
    if (_pass.text != _cpass.text) {
      setState(() => _err = 'Passwords do not match');
      return;
    }
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/api/auth/set-password'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'name': _sName.text.trim(),
              'email': _sEmail.text.trim().toLowerCase(),
              'phone': _sPhone.text.trim(),
              'password': _pass.text,
              'otp': _otp.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200 || r.statusCode == 201) {
        final d = jsonDecode(r.body);
        await _navigateAfterAuth(
          name: _sName.text.trim(),
          email: _sEmail.text.trim().toLowerCase(),
          userId: d['userId'] ?? '',
          profileComplete: false,
          avatar: '',
        );
      } else {
        setState(() {
          _err = (jsonDecode(r.body)['error'] ?? 'Registration failed')
              as String;
        });
      }
    } catch (e) {
      debugPrint('Login error: $e');
      setState(() => _err = 'Connection error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _googleSignIn() async {
    setState(() {
      _loading = true;
      _err = '';
    });
    try {
      final cred =
          await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
      final u = cred.user!;
      await _navigateAfterAuth(
        name: u.displayName ?? '',
        email: u.email ?? '',
        userId: '',
        profileComplete: false,
        avatar: u.photoURL ?? '',
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _err = 'Google sign-in failed.';
        });
      }
    }
  }

  Future<void> _navigateAfterAuth({
    required String name,
    required String email,
    required String userId,
    required bool profileComplete,
    required String avatar,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('isLoggedIn', true);
    await p.setString('userName', name.isNotEmpty ? name : 'CineSocial Fan');
    await p.setString('userEmail', email);
    final handle = userId.isNotEmpty ? userId : 'user_${email.split('@')[0]}';
    await p.setString('userHandle', handle);
    await p.setString('profile_handle', handle);
    await p.setString('profile_name', name);
    await p.setString('profile_avatar', avatar);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, _, _) => profileComplete
            ? const MainScreen()
            : ProfileSetupScreen(
                userId: handle,
                initialName: name,
                initialEmail: email,
                initialAvatar: avatar,
              ),
        transitionsBuilder: (_, a, _, c) =>
            FadeTransition(opacity: a, child: c),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  void _onForgotPassword() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Enter your email in Sign Up to verify via OTP or contact support.',
          style: GoogleFonts.dmSans(fontSize: 12),
        ),
        backgroundColor: const Color(0xFF1A162B),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── UI Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final sz = MediaQuery.of(context).size;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF060610),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 3 auto-scrolling rows of Tollywood stars & directors
            Column(
              children: [
                Expanded(
                  child: _photoRow(
                      [..._row1Actors, ..._row1Actors, ..._row1Actors], _sc1),
                ),
                Expanded(
                  child: _photoRow(
                      [..._row2Actors, ..._row2Actors, ..._row2Actors], _sc2),
                ),
                Expanded(
                  child: _photoRow(
                      [..._row3Actors, ..._row3Actors, ..._row3Actors], _sc3),
                ),
              ],
            ),

            // Soft dark scrim so photos stay visible behind the frosted card
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.42),
                    Colors.black.withValues(alpha: 0.28),
                    Colors.black.withValues(alpha: 0.48),
                  ],
                ),
              ),
            ),

            // Foreground content
            SafeArea(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: sz.height -
                        MediaQuery.of(context).padding.top -
                        MediaQuery.of(context).padding.bottom,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 12),
                        _topHeader(),
                        const SizedBox(height: 16),
                        _glassCard(),
                        const SizedBox(height: 14),
                        Text(
                          '\u201cCinema is the mirror of the soul \u2014 and\nTollywood paints it in gold.\u201d',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: const Color(0xFF4ECDC4),
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w500,
                            height: 1.45,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.8),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photoRow(List<_Actor> items, ScrollController sc) => ListView.builder(
        controller: sc,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        itemBuilder: (_, i) => Container(
          width: 108,
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.10),
              width: 0.6,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  items[i].imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _placeholder(items[i]),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 22, 6, 6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.92),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          items[i].name,
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: items[i].accent.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(
                              color: items[i].accent.withValues(alpha: 0.6),
                              width: 0.7,
                            ),
                          ),
                          child: Text(
                            items[i].tag,
                            style: GoogleFonts.outfit(
                              fontSize: 7,
                              color: items[i].accent,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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

  Widget _placeholder(_Actor actor) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              actor.accent.withValues(alpha: 0.35),
              const Color(0xFF060610),
            ],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.movie_outlined,
                color: actor.accent.withValues(alpha: 0.7), size: 26),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                actor.name,
                style: GoogleFonts.outfit(fontSize: 9, color: Colors.white60),
                textAlign: TextAlign.center,
                maxLines: 2,
              ),
            ),
          ],
        ),
      );

  // Cyan-to-pink CINESOCIAL title + subtitle + stats
  Widget _topHeader() => Column(
        children: [
          ShaderMask(
            shaderCallback: (b) => const LinearGradient(
              colors: [Color(0xFF00E5FF), Color(0xFFFF2E93)],
            ).createShader(b),
            child: Text(
              'CINESOCIAL',
              style: GoogleFonts.bebasNeue(
                fontSize: 42,
                letterSpacing: 7,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Where Tollywood fans unite, celebrate & connect.',
            style: GoogleFonts.dmSans(fontSize: 12, color: Colors.white70),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _stat('2M+', 'FANS'),
              _statDivider(),
              _stat('500+', 'FILMS'),
              _statDivider(),
              _stat('50+', 'HEROES'),
            ],
          ),
        ],
      );

  Widget _stat(String value, String label) => Column(
        children: [
          Text(
            value,
            style: GoogleFonts.bebasNeue(
              fontSize: 22,
              color: Colors.white,
              letterSpacing: 1.5,
            ),
          ),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 9,
              color: Colors.white.withValues(alpha: 0.65),
              letterSpacing: 1.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );

  Widget _statDivider() => Container(
        height: 24,
        width: 1,
        margin: const EdgeInsets.symmetric(horizontal: 14),
        color: Colors.white.withValues(alpha: 0.25),
      );

  // Frosted glass card matching screenshot
  Widget _glassCard() => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.black.withValues(alpha: 0.42),
                  Colors.black.withValues(alpha: 0.30),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header: orange clapperboard badge + Welcome back
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF7A00), Color(0xFFFF3D00)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFFFF5722).withValues(alpha: 0.45),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.movie_filter_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tab == _AuthTab.login
                                ? 'Welcome back'
                                : 'Create account',
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            _tab == _AuthTab.login
                                ? 'Sign in to keep the reel rolling.'
                                : 'Join 2M+ Tollywood fans today.',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: Colors.white54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // LOGIN / SIGN UP pill toggle
                Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.36),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                  child: Row(
                    children: [
                      _tabButton('CREATE ACCOUNT', _AuthTab.signup),
                      _tabButton('LOGIN', _AuthTab.login),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: _tab == _AuthTab.login ? _loginForm() : _signupForm(),
                ),

                if (_err.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.red.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline,
                            color: Colors.redAccent, size: 15),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _err,
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: Colors.redAccent,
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
        ),
      );

  Widget _tabButton(String label, _AuthTab target) {
    final active = _tab == target;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _tab = target;
          _err = '';
          _step = _SignupStep.details;
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            gradient: active
                ? const LinearGradient(
                    colors: [Color(0xFFFF8C00), Color(0xFFFF4D00)],
                  )
                : null,
            borderRadius: BorderRadius.circular(27),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: const Color(0xFFFF5722).withValues(alpha: 0.4),
                      blurRadius: 10,
                    ),
                  ]
                : [],
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                color: active ? Colors.white : Colors.white54,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Grouped EMAIL + PASSWORD box matching the screenshot
  Widget _loginForm() => Form(
        key: _lKey,
        child: Column(
          key: const ValueKey('login_form'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
              child: Column(
                children: [
                  // Email row
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    child: Row(
                      children: [
                        const Icon(Icons.alternate_email_rounded,
                            color: Colors.white54, size: 18),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'EMAIL',
                                style: GoogleFonts.outfit(
                                  fontSize: 9.5,
                                  color: Colors.white54,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              TextFormField(
                                controller: _lEmail,
                                keyboardType: TextInputType.emailAddress,
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Enter email';
                                  }
                                  if (!v.contains('@')) return 'Invalid email';
                                  return null;
                                },
                                style: GoogleFonts.dmSans(
                                  fontSize: 13.5,
                                  color: Colors.white,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'you@cinesocial.com',
                                  hintStyle: GoogleFonts.dmSans(
                                    fontSize: 13,
                                    color: Colors.white38,
                                  ),
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8),
                                  filled: true,
                                  fillColor:
                                      Colors.white.withValues(alpha: 0.05),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide.none,
                                  ),
                                  errorStyle: GoogleFonts.dmSans(
                                    color: Colors.redAccent,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                  // Password row
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_outline_rounded,
                            color: Colors.white54, size: 18),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PASSWORD',
                                style: GoogleFonts.outfit(
                                  fontSize: 9.5,
                                  color: Colors.white54,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              TextFormField(
                                controller: _lPass,
                                obscureText: !_loginPassVisible,
                                validator: (v) => (v == null || v.length < 6)
                                    ? 'Min 6 characters'
                                    : null,
                                style: GoogleFonts.dmSans(
                                  fontSize: 13.5,
                                  color: Colors.white,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Enter your password',
                                  hintStyle: GoogleFonts.dmSans(
                                    fontSize: 13,
                                    color: Colors.white38,
                                  ),
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8),
                                  filled: true,
                                  fillColor:
                                      Colors.white.withValues(alpha: 0.05),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide.none,
                                  ),
                                  errorStyle: GoogleFonts.dmSans(
                                    color: Colors.redAccent,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => setState(
                              () => _loginPassVisible = !_loginPassVisible),
                          icon: Icon(
                            _loginPassVisible
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: Colors.white54,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Forgot password link
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _onForgotPassword,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Forgot password?',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    color: const Color(0xFFFF9E40),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),

            _signInButton(
              label: 'Sign in',
              showArrow: true,
              onTap: _loading ? null : _login,
            ),
            const SizedBox(height: 14),
            _orDivider(),
            const SizedBox(height: 14),
            _googleButton(),
            const SizedBox(height: 16),

            // Footer
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'New to CineSocial? ',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    color: Colors.white54,
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() {
                    _tab = _AuthTab.signup;
                    _err = '';
                    _step = _SignupStep.details;
                  }),
                  child: Text(
                    'Create an account',
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      color: const Color(0xFFFF9E40),
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: const Color(0xFFFF9E40),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _signupForm() {
    switch (_step) {
      case _SignupStep.details:
        return Form(
          key: _sKey,
          child: Column(
            key: const ValueKey('signup_details'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _stepBadge('Step 1 of 3 · Your Details'),
              const SizedBox(height: 12),
              _field(
                _sName,
                'FULL NAME',
                'Your full name',
                Icons.person_outline_rounded,
              ),
              const SizedBox(height: 10),
              _field(
                _sEmail,
                'EMAIL ADDRESS',
                'you@cinesocial.com',
                Icons.mail_outline_rounded,
                type: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Enter email';
                  if (!v.contains('@')) return 'Invalid email';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              _phoneField(),
              const SizedBox(height: 16),
              _signInButton(
                label: 'SEND EMAIL OTP',
                onTap: _loading ? null : _sendOtp,
              ),
              const SizedBox(height: 14),
              _orDivider(),
              const SizedBox(height: 12),
              _googleButton(),
            ],
          ),
        );
      case _SignupStep.otp:
        return Column(
          key: const ValueKey('signup_otp'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _stepBadge('Step 2 of 3 · Verify OTP'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF4ECDC4).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF4ECDC4).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.mark_email_read_outlined,
                      color: Color(0xFF4ECDC4), size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'OTP sent to ${_sEmail.text}',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: const Color(0xFF4ECDC4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Builder(
              builder: (_) {
                final base = PinTheme(
                  width: 44,
                  height: 50,
                  textStyle: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                    ),
                  ),
                );
                return Center(
                  child: Pinput(
                    controller: _otp,
                    length: 6,
                    defaultPinTheme: base,
                    focusedPinTheme: base.copyWith(
                      decoration: base.decoration!.copyWith(
                        color: const Color(0xFFFF5722).withValues(alpha: 0.15),
                        border: Border.all(
                            color: const Color(0xFFFF5722), width: 1.8),
                      ),
                    ),
                    onCompleted: (_) => _verifyOtp(),
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            _signInButton(
              label: 'VERIFY OTP',
              onTap: _loading ? null : _verifyOtp,
            ),
            const SizedBox(height: 10),
            Center(
              child: GestureDetector(
                onTap: () => setState(() {
                  _step = _SignupStep.details;
                  _otp.clear();
                  _err = '';
                }),
                child: Text(
                  'Back / Resend OTP',
                  style: GoogleFonts.dmSans(
                    fontSize: 12.5,
                    color: const Color(0xFFFF9E40),
                    decoration: TextDecoration.underline,
                    decorationColor: const Color(0xFFFF9E40),
                  ),
                ),
              ),
            ),
          ],
        );
      case _SignupStep.password:
        return Column(
          key: const ValueKey('signup_password'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _stepBadge('Step 3 of 3 · Set Password'),
            const SizedBox(height: 8),
            Text(
              'Create a password to log in next time without OTP.',
              style: GoogleFonts.dmSans(fontSize: 12, color: Colors.white54),
            ),
            const SizedBox(height: 14),
            _passField(
              _pass,
              'CREATE PASSWORD',
              'Min 6 characters',
              _passVisible,
              () => setState(() => _passVisible = !_passVisible),
            ),
            const SizedBox(height: 12),
            _passField(
              _cpass,
              'CONFIRM PASSWORD',
              'Re-enter password',
              _confirmPassVisible,
              () => setState(() => _confirmPassVisible = !_confirmPassVisible),
            ),
            const SizedBox(height: 18),
            _signInButton(
              label: 'CREATE ACCOUNT',
              onTap: _loading ? null : _setPass,
            ),
          ],
        );
    }
  }

  Widget _stepBadge(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFF5722).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFFFF5722).withValues(alpha: 0.4),
          ),
        ),
        child: Text(
          text,
          style: GoogleFonts.outfit(
            fontSize: 12,
            color: const Color(0xFFFF9E40),
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
      );

  InputDecoration _inputDecoration(String hint, IconData icon) =>
      InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.dmSans(fontSize: 13, color: Colors.white38),
        prefixIcon: Icon(icon, color: Colors.white54, size: 18),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.06),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFF5722), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
        errorStyle: GoogleFonts.dmSans(color: Colors.redAccent, fontSize: 11),
      );

  Widget _field(
    TextEditingController c,
    String label,
    String hint,
    IconData icon, {
    TextInputType type = TextInputType.text,
    String? Function(String?)? validator,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 10,
              color: Colors.white54,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 5),
          TextFormField(
            controller: c,
            keyboardType: type,
            validator: validator ??
                (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            style: GoogleFonts.dmSans(fontSize: 14, color: Colors.white),
            decoration: _inputDecoration(hint, icon),
          ),
        ],
      );

  Widget _passField(
    TextEditingController c,
    String label,
    String hint,
    bool visible,
    VoidCallback toggle,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 10,
              color: Colors.white54,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 5),
          TextFormField(
            controller: c,
            obscureText: !visible,
            validator: (v) =>
                (v == null || v.length < 6) ? 'Min 6 characters' : null,
            style: GoogleFonts.dmSans(fontSize: 14, color: Colors.white),
            decoration: _inputDecoration(hint, Icons.lock_outline_rounded)
                .copyWith(
              suffixIcon: GestureDetector(
                onTap: toggle,
                child: Icon(
                  visible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: Colors.white54,
                  size: 19,
                ),
              ),
            ),
          ),
        ],
      );

  Widget _phoneField() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MOBILE PHONE NUMBER',
            style: GoogleFonts.outfit(
              fontSize: 10,
              color: Colors.white54,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Text(
                  '\u{1F1EE}\u{1F1F3} +91',
                  style: GoogleFonts.dmSans(fontSize: 13, color: Colors.white),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: _sPhone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: GoogleFonts.dmSans(fontSize: 14, color: Colors.white),
                  decoration:
                      _inputDecoration('98765 43210', Icons.phone_outlined),
                ),
              ),
            ],
          ),
        ],
      );

  Widget _orDivider() => Row(
        children: [
          Expanded(
              child: Divider(color: Colors.white.withValues(alpha: 0.14))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'or continue with',
              style: GoogleFonts.dmSans(fontSize: 11.5, color: Colors.white54),
            ),
          ),
          Expanded(
              child: Divider(color: Colors.white.withValues(alpha: 0.14))),
        ],
      );

  Widget _signInButton({
    required String label,
    VoidCallback? onTap,
    bool showArrow = false,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          opacity: onTap == null ? 0.5 : 1.0,
          duration: const Duration(milliseconds: 200),
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF4D00), Color(0xFFFF9800)],
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF5722).withValues(alpha: 0.48),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Center(
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.4,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: GoogleFonts.outfit(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: Colors.white,
                          ),
                        ),
                        if (showArrow) ...[
                          const SizedBox(width: 10),
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.28),
                            ),
                            child: const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      );

  Widget _googleButton() => GestureDetector(
        onTap: _loading ? null : _googleSignIn,
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: SizedBox(
                  width: 15,
                  height: 15,
                  child: CustomPaint(painter: _GoogleGPainter()),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Continue with Google',
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
}

/// Crisp 4-color Google "G" mark painted natively with zero network dependency.
class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final stroke = size.width * 0.22;
    final rect = Rect.fromCircle(center: center, radius: radius - stroke / 2);

    Paint arcPaint(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red (top), Yellow (left-top), Green (bottom), Blue (right + bar)
    canvas.drawArc(rect, -2.55, 1.85, false, arcPaint(const Color(0xFFEA4335)));
    canvas.drawArc(rect, 2.55, 1.18, false, arcPaint(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, 0.55, 2.0, false, arcPaint(const Color(0xFF34A853)));
    canvas.drawArc(rect, -0.15, 0.85, false, arcPaint(const Color(0xFF4285F4)));

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(size.width - stroke * 0.2, center.dy),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
