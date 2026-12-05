// lib/profile_setup_screen.dart
// ─────────────────────────────────────────────────────────────────────────────
// CineSocial — Mandatory Profile Setup Wizard (Instagram-style onboarding)
// Shown after first login. User sets avatar, name, handle, bio, DOB, gender.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/main.dart';

class ProfileSetupScreen extends StatefulWidget {
  final String userId;
  final String initialName;
  final String initialEmail;
  final String initialAvatar;

  const ProfileSetupScreen({
    super.key,
    required this.userId,
    required this.initialName,
    this.initialEmail = '',
    this.initialAvatar = '',
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isSaving = false;

  // Form data
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _handleCtrl = TextEditingController();
  final TextEditingController _bioCtrl = TextEditingController();
  String _dob = '';
  String _gender = '';
  String _avatarBase64 = '';
  String _avatarInitial = 'C';
  Color _avatarColor = const Color(0xFF8B5CF6);
  final ImagePicker _picker = ImagePicker();

  // Validation
  String _nameError = '';
  String _handleError = '';

  final List<Color> _avatarColors = [
    const Color(0xFF8B5CF6),
    const Color(0xFFEC4899),
    const Color(0xFF06B6D4),
    const Color(0xFF10B981),
    const Color(0xFFF59E0B),
    const Color(0xFFEF4444),
    const Color(0xFF3B82F6),
    const Color(0xFFFF6B35),
  ];

  final List<String> _genderOptions = ['Male', 'Female', 'Non-binary', 'Prefer not to say'];

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();

    // Pre-fill from login data
    _nameCtrl.text = widget.initialName;
    _avatarInitial = widget.initialName.isNotEmpty ? widget.initialName[0].toUpperCase() : 'C';

    // Auto-suggest handle from email or name
    final emailPart = widget.initialEmail.isNotEmpty
        ? widget.initialEmail.split('@')[0]
        : widget.initialName.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
    _handleCtrl.text = '@${emailPart.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_')}';

    // If user already has an avatar URL (e.g. from Google)
    if (widget.initialAvatar.isNotEmpty &&
        widget.initialAvatar.length > 3 &&
        !RegExp(r'^[A-Z]$').hasMatch(widget.initialAvatar)) {
      // It's a real avatar, skip avatar step if they want
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _animController.dispose();
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage == 0) {
      // Avatar page — always allow next (avatar is optional)
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
      setState(() => _currentPage = 1);
    } else if (_currentPage == 1) {
      if (!_validateNameHandle()) return;
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
      setState(() => _currentPage = 2);
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
      setState(() => _currentPage--);
    }
  }

  bool _validateNameHandle() {
    bool valid = true;
    setState(() {
      _nameError = '';
      _handleError = '';
    });

    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Please enter your display name');
      valid = false;
    } else if (name.length < 2) {
      setState(() => _nameError = 'Name must be at least 2 characters');
      valid = false;
    }

    final handle = _handleCtrl.text.trim();
    if (handle.isEmpty || handle == '@') {
      setState(() => _handleError = 'Please enter a username');
      valid = false;
    } else if (!handle.startsWith('@')) {
      setState(() => _handleError = 'Username must start with @');
      valid = false;
    } else if (handle.length < 3) {
      setState(() => _handleError = 'Username too short');
      valid = false;
    }

    return valid;
  }

  Future<void> _pickImage() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 70,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final base64Str = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      setState(() => _avatarBase64 = base64Str);
    } catch (e) {
      debugPrint('Image pick error: $e');
    }
  }

  Future<void> _pickImageFromCamera() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 70,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final base64Str = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      setState(() => _avatarBase64 = base64Str);
    } catch (e) {
      debugPrint('Camera pick error: $e');
    }
  }

  Future<void> _saveAndEnterApp() async {
    if (!_validateNameHandle()) {
      _pageController.animateToPage(1,
        duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
      setState(() => _currentPage = 1);
      return;
    }

    setState(() => _isSaving = true);

    try {
      final handle = _handleCtrl.text.trim();
      final name   = _nameCtrl.text.trim();
      final bio    = _bioCtrl.text.trim();

      // Determine avatar to save
      String avatarToSave = _avatarBase64.isNotEmpty
          ? _avatarBase64
          : (widget.initialAvatar.isNotEmpty ? widget.initialAvatar : _avatarInitial);

      // POST to backend
      final response = await http.post(
        Uri.parse('$baseUrl/api/profile'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'handle':          handle,
          'name':            name,
          'bio':             bio,
          'avatar':          avatarToSave,
          'dob':             _dob,
          'gender':          _gender,
          'accountType':     'User',
          'profileComplete': true,
        }),
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        // Persist to SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isLoggedIn', true);
        await prefs.setBool('profileComplete', true);
        await prefs.setString('profile_handle', handle);
        await prefs.setString('profile_name', name);
        await prefs.setString('profile_bio', bio);
        await prefs.setString('profile_avatar', avatarToSave);
        await prefs.setString('profile_dob', _dob);
        await prefs.setString('profile_gender', _gender);
        await prefs.setString('profile_accountType', 'User');
        await prefs.setString('userHandle', handle);

        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (_, a, __) => const MainScreen(),
            transitionsBuilder: (_, a, __, child) =>
                FadeTransition(opacity: a, child: child),
            transitionDuration: const Duration(milliseconds: 500),
          ),
        );
      } else {
        final err = json.decode(response.body);
        if (mounted) {
          _showError(err['message'] ?? 'Failed to save profile');
        }
      }
    } catch (e) {
      debugPrint('Profile save error: $e');
      // Still let them in — save locally and continue
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isLoggedIn', true);
      await prefs.setBool('profileComplete', true);
      await prefs.setString('profile_handle', _handleCtrl.text.trim());
      await prefs.setString('profile_name', _nameCtrl.text.trim());
      await prefs.setString('profile_bio', _bioCtrl.text.trim());
      await prefs.setString('profile_dob', _dob);
      await prefs.setString('profile_gender', _gender);

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, a, __) => const MainScreen(),
          transitionsBuilder: (_, a, __, child) =>
              FadeTransition(opacity: a, child: child),
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: const Color(0xFFEF4444),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      content: Text(msg, style: GoogleFonts.outfit(color: Colors.white)),
    ));
  }

  // ─── BUILD ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07060E),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Column(
            children: [
              _buildTopBar(),
              _buildProgressBar(),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _buildAvatarPage(),
                    _buildNameHandlePage(),
                    _buildBioDetailsPage(),
                  ],
                ),
              ),
              _buildBottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          if (_currentPage > 0)
            GestureDetector(
              onTap: _prevPage,
              child: Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white70, size: 16),
              ),
            )
          else
            const SizedBox(width: 36),
          const Spacer(),
          ShaderMask(
            shaderCallback: (b) => const LinearGradient(
              colors: [Color(0xFFFC913A), Color(0xFF8B5CF6)],
            ).createShader(b),
            child: Text(
              'CINESOCIAL',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
                color: Colors.white,
              ),
            ),
          ),
          const Spacer(),
          // Skip (only page 0)
          if (_currentPage == 0)
            GestureDetector(
              onTap: _nextPage,
              child: Text(
                'Skip',
                style: GoogleFonts.outfit(
                  color: Colors.white38,
                  fontSize: 14,
                ),
              ),
            )
          else
            const SizedBox(width: 36),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Row(
        children: List.generate(3, (i) {
          final isActive = i <= _currentPage;
          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: i < 2 ? 8 : 0),
              height: 3,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: isActive
                    ? const LinearGradient(
                        colors: [Color(0xFFFC913A), Color(0xFF8B5CF6)],
                      )
                    : null,
                color: isActive ? null : Colors.white12,
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          onPressed: _isSaving
              ? null
              : (_currentPage < 2 ? _nextPage : _saveAndEnterApp),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
          child: Ink(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFC913A), Color(0xFF8B5CF6)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: _isSaving
                  ? const SizedBox(
                      width: 22, height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _currentPage < 2 ? 'CONTINUE' : 'ENTER CINESOCIAL →',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── PAGE 0: AVATAR ────────────────────────────────────────────────────────
  Widget _buildAvatarPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 24),
          Text(
            'Set your profile photo',
            style: GoogleFonts.outfit(
              fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'This is how you\'ll appear to other CineSocial fans',
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 14, color: Colors.white38, height: 1.5,
            ),
          ),
          const SizedBox(height: 40),

          // Avatar preview
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              GestureDetector(
                onTap: _showAvatarOptions,
                child: Container(
                  width: 140, height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _avatarBase64.isEmpty
                        ? LinearGradient(
                            colors: [
                              _avatarColor,
                              _avatarColor.withValues(alpha: 0.6),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color: _avatarColor.withValues(alpha: 0.4),
                        blurRadius: 30,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: _avatarBase64.isNotEmpty
                        ? _buildBase64Avatar(_avatarBase64)
                        : (widget.initialAvatar.startsWith('http')
                            ? Image.network(widget.initialAvatar, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _buildInitialAvatar())
                            : _buildInitialAvatar()),
                  ),
                ),
              ),
              GestureDetector(
                onTap: _showAvatarOptions,
                child: Container(
                  width: 40, height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFC913A), Color(0xFF8B5CF6)],
                    ),
                    border: Border.all(color: const Color(0xFF07060E), width: 3),
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18),
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),

          // Color picker for initial avatar
          if (_avatarBase64.isEmpty) ...[
            Text(
              'Choose avatar color',
              style: GoogleFonts.outfit(
                fontSize: 13, color: Colors.white38, letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12, runSpacing: 12,
              alignment: WrapAlignment.center,
              children: _avatarColors.map((c) {
                final isSelected = c.value == _avatarColor.value;
                return GestureDetector(
                  onTap: () => setState(() => _avatarColor = c),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? Colors.white : Colors.transparent,
                        width: 3,
                      ),
                      boxShadow: isSelected
                          ? [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 12)]
                          : [],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],

          const SizedBox(height: 32),

          // Upload options row
          Row(
            children: [
              Expanded(
                child: _buildAvatarOptionBtn(
                  icon: Icons.photo_library_outlined,
                  label: 'Gallery',
                  onTap: _pickImage,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildAvatarOptionBtn(
                  icon: Icons.camera_alt_outlined,
                  label: 'Camera',
                  onTap: _pickImageFromCamera,
                ),
              ),
            ],
          ),

          if (_avatarBase64.isNotEmpty) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => setState(() => _avatarBase64 = ''),
              icon: const Icon(Icons.close_rounded, color: Colors.white38, size: 16),
              label: Text(
                'Remove photo',
                style: GoogleFonts.outfit(color: Colors.white38, fontSize: 13),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAvatarOptionBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white60, size: 18),
            const SizedBox(width: 8),
            Text(label, style: GoogleFonts.outfit(color: Colors.white70, fontSize: 14)),
          ],
        ),
      ),
    );
  }

  Widget _buildInitialAvatar() {
    return Container(
      color: _avatarColor,
      child: Center(
        child: Text(
          _avatarInitial,
          style: GoogleFonts.outfit(
            fontSize: 56, fontWeight: FontWeight.w900, color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildBase64Avatar(String base64Str) {
    try {
      final bytes = base64Decode(base64Str.split(',').last);
      return Image.memory(bytes, fit: BoxFit.cover);
    } catch (_) {
      return _buildInitialAvatar();
    }
  }

  void _showAvatarOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111827),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            _bottomSheetOption(
              icon: Icons.photo_library_outlined,
              label: 'Choose from Gallery',
              onTap: () { Navigator.pop(context); _pickImage(); },
            ),
            const SizedBox(height: 12),
            _bottomSheetOption(
              icon: Icons.camera_alt_outlined,
              label: 'Take a Photo',
              onTap: () { Navigator.pop(context); _pickImageFromCamera(); },
            ),
            if (_avatarBase64.isNotEmpty) ...[
              const SizedBox(height: 12),
              _bottomSheetOption(
                icon: Icons.delete_outline_rounded,
                label: 'Remove Photo',
                onTap: () { Navigator.pop(context); setState(() => _avatarBase64 = ''); },
                color: const Color(0xFFEF4444),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _bottomSheetOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = Colors.white,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, color: color.withValues(alpha: 0.8), size: 20),
            const SizedBox(width: 14),
            Text(label, style: GoogleFonts.outfit(color: color, fontSize: 15)),
          ],
        ),
      ),
    );
  }

  // ─── PAGE 1: NAME & HANDLE ─────────────────────────────────────────────────
  Widget _buildNameHandlePage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          Text(
            'What\'s your name?',
            style: GoogleFonts.outfit(
              fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pick a display name and a unique @handle',
            style: GoogleFonts.outfit(fontSize: 14, color: Colors.white38, height: 1.5),
          ),
          const SizedBox(height: 36),

          _buildInputLabel('DISPLAY NAME'),
          const SizedBox(height: 8),
          _buildTextField(
            controller: _nameCtrl,
            hint: 'e.g. Srinivas Reddy',
            icon: Icons.person_outline_rounded,
            error: _nameError,
            onChanged: (v) {
              setState(() {
                _nameError = '';
                if (v.isNotEmpty) _avatarInitial = v[0].toUpperCase();
              });
            },
          ),
          if (_nameError.isNotEmpty) _buildErrorText(_nameError),

          const SizedBox(height: 24),

          _buildInputLabel('USERNAME'),
          const SizedBox(height: 8),
          _buildTextField(
            controller: _handleCtrl,
            hint: '@your_username',
            icon: Icons.alternate_email_rounded,
            error: _handleError,
            onChanged: (_) => setState(() => _handleError = ''),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[@a-zA-Z0-9_.]')),
            ],
          ),
          if (_handleError.isNotEmpty) _buildErrorText(_handleError),

          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: Color(0xFF8B5CF6), size: 16),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Your @handle is how other fans find and mention you',
                    style: GoogleFonts.outfit(
                      color: Colors.white54, fontSize: 12, height: 1.4,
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

  // ─── PAGE 2: BIO, DOB, GENDER ──────────────────────────────────────────────
  Widget _buildBioDetailsPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          Text(
            'Tell fans about you',
            style: GoogleFonts.outfit(
              fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your bio, date of birth, and gender',
            style: GoogleFonts.outfit(fontSize: 14, color: Colors.white38, height: 1.5),
          ),
          const SizedBox(height: 32),

          _buildInputLabel('BIO (OPTIONAL)'),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: TextField(
              controller: _bioCtrl,
              maxLines: 3,
              maxLength: 150,
              style: GoogleFonts.outfit(color: Colors.white, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Movie buff 🎬 | Telugu Cinema Fan | Reviews & Theatre Vibes',
                hintStyle: GoogleFonts.outfit(color: Colors.white24, fontSize: 14),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(16),
                counterStyle: GoogleFonts.outfit(color: Colors.white24, fontSize: 11),
              ),
            ),
          ),

          const SizedBox(height: 24),

          _buildInputLabel('DATE OF BIRTH (OPTIONAL)'),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _pickDob,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  Icon(Icons.cake_outlined,
                      color: _dob.isNotEmpty ? const Color(0xFFFC913A) : Colors.white38,
                      size: 20),
                  const SizedBox(width: 12),
                  Text(
                    _dob.isNotEmpty ? _dob : 'Select your birthday',
                    style: GoogleFonts.outfit(
                      color: _dob.isNotEmpty ? Colors.white : Colors.white38,
                      fontSize: 15,
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white24, size: 20),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          _buildInputLabel('GENDER (OPTIONAL)'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10, runSpacing: 10,
            children: _genderOptions.map((g) {
              final isSelected = _gender == g;
              return GestureDetector(
                onTap: () => setState(() => _gender = g),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: isSelected
                        ? const LinearGradient(
                            colors: [Color(0xFFFC913A), Color(0xFF8B5CF6)],
                          )
                        : null,
                    color: isSelected ? null : Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: isSelected ? Colors.transparent : Colors.white12,
                    ),
                  ),
                  child: Text(
                    g,
                    style: GoogleFonts.outfit(
                      color: isSelected ? Colors.white : Colors.white60,
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 24),

          // Profile preview card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _avatarColor,
                  ),
                  child: ClipOval(
                    child: _avatarBase64.isNotEmpty
                        ? _buildBase64Avatar(_avatarBase64)
                        : (widget.initialAvatar.startsWith('http')
                            ? Image.network(widget.initialAvatar, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Center(
                                  child: Text(_avatarInitial,
                                    style: GoogleFonts.outfit(
                                      fontSize: 22, fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    )),
                                ))
                            : Center(
                                child: Text(_avatarInitial,
                                  style: GoogleFonts.outfit(
                                    fontSize: 22, fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  )),
                              )),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _nameCtrl.text.isNotEmpty ? _nameCtrl.text : 'Your Name',
                        style: GoogleFonts.outfit(
                          color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _handleCtrl.text.isNotEmpty ? _handleCtrl.text : '@handle',
                        style: GoogleFonts.outfit(color: Colors.white38, fontSize: 13),
                      ),
                      if (_bioCtrl.text.isNotEmpty)
                        Text(
                          _bioCtrl.text,
                          style: GoogleFonts.outfit(color: Colors.white54, fontSize: 12),
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.outfit(
        color: Colors.white38, fontSize: 11,
        fontWeight: FontWeight.w700, letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    String error = '',
    ValueChanged<String>? onChanged,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: error.isNotEmpty ? 0.03 : 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: error.isNotEmpty
              ? const Color(0xFFEF4444).withValues(alpha: 0.6)
              : Colors.white12,
        ),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        inputFormatters: inputFormatters,
        style: GoogleFonts.outfit(color: Colors.white, fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.outfit(color: Colors.white24, fontSize: 15),
          prefixIcon: Icon(icon, color: Colors.white38, size: 20),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        ),
      ),
    );
  }

  Widget _buildErrorText(String msg) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4),
      child: Text(
        msg,
        style: GoogleFonts.outfit(
          color: const Color(0xFFEF4444), fontSize: 12,
        ),
      ),
    );
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 20),
      firstDate: DateTime(1950),
      lastDate: DateTime(now.year - 10),
      builder: (ctx, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF8B5CF6),
            surface: Color(0xFF111827),
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _dob = '${picked.day.toString().padLeft(2, '0')}/'
               '${picked.month.toString().padLeft(2, '0')}/'
               '${picked.year}';
      });
    }
  }
}
