import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_service.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_confirmation_screen.dart';

/// Shows a bottom sheet for logging a ticket booked externally via District app.
/// Pre-fills [movieTitle] and [moviePoster] from the trending card.
Future<void> showDistrictBookingSheet(
  BuildContext context, {
  required String movieTitle,
  required String moviePoster,
  required String movieId,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _DistrictBookingSheet(
      movieTitle: movieTitle,
      moviePoster: moviePoster,
      movieId: movieId,
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────

class _DistrictBookingSheet extends StatefulWidget {
  final String movieTitle;
  final String moviePoster;
  final String movieId;

  const _DistrictBookingSheet({
    required this.movieTitle,
    required this.moviePoster,
    required this.movieId,
  });

  @override
  State<_DistrictBookingSheet> createState() => _DistrictBookingSheetState();
}

class _DistrictBookingSheetState extends State<_DistrictBookingSheet>
    with SingleTickerProviderStateMixin {
  // ── Controllers ────────────────────────────────────────────────────────────
  late TextEditingController _theatreCtrl;
  late TextEditingController _seatsCtrl;
  late TextEditingController _amountCtrl;
  late TextEditingController _timeCtrl;
  final _formKey = GlobalKey<FormState>();

  DateTime? _selectedDate;
  bool _isSubmitting = false;

  // ── Animation ──────────────────────────────────────────────────────────────
  late AnimationController _anim;
  late Animation<double> _scale;

  // ── Colors ─────────────────────────────────────────────────────────────────
  static const _bg    = Color(0xFF080818);
  static const _card  = Color(0xFF111128);
  static const _cyan  = Color(0xFF00F0FF);
  static const _pink  = Color(0xFFFF0055);

  @override
  void initState() {
    super.initState();
    _theatreCtrl = TextEditingController();
    _seatsCtrl   = TextEditingController();
    _amountCtrl  = TextEditingController();
    _timeCtrl    = TextEditingController();

    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _scale = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);
    _anim.forward();
  }

  @override
  void dispose() {
    _theatreCtrl.dispose();
    _seatsCtrl.dispose();
    _amountCtrl.dispose();
    _timeCtrl.dispose();
    _anim.dispose();
    super.dispose();
  }

  // ── Pick date ──────────────────────────────────────────────────────────────
  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 90)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: _cyan,
            onPrimary: Colors.black,
            surface: Color(0xFF111128),
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  // ── Pick time ──────────────────────────────────────────────────────────────
  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: _cyan,
            onPrimary: Colors.black,
            surface: Color(0xFF111128),
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _timeCtrl.text = picked.format(context);
      });
    }
  }

  // ── Submit ─────────────────────────────────────────────────────────────────
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null) {
      _showError('Please select a date');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final seats = _seatsCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      final booking = await BookingService.createBooking(
        movieId:     widget.movieId,
        movieTitle:  widget.movieTitle,
        moviePoster: widget.moviePoster,
        showtimeId:  'DISTRICT_${DateTime.now().millisecondsSinceEpoch}',
        theatreId:   'DISTRICT',
        theatreName: _theatreCtrl.text.trim(),
        date:        _selectedDate!.toIso8601String().split('T')[0],
        time:        _timeCtrl.text.trim(),
        seats:       seats,
        totalAmount: int.tryParse(_amountCtrl.text.trim()) ?? 0,
        paymentId:   'DISTRICT_BOOKING',
      );

      if (mounted) {
        Navigator.pop(context); // close sheet
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BookingConfirmationScreen(booking: booking),
          ),
        );
      }
    } catch (e) {
      if (mounted) _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.outfit()),
        backgroundColor: _pink,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return ScaleTransition(
      scale: _scale,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        decoration: BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _cyan.withValues(alpha: 0.25), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _cyan.withValues(alpha: 0.12),
              blurRadius: 40,
              spreadRadius: 4,
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottom),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header ─────────────────────────────────────────────
                  Row(
                    children: [
                      // District badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF6C00FF), Color(0xFF00C6FF)],
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'DISTRICT',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Log Your Booking',
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close,
                              size: 16, color: Colors.white38),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Record your District ticket so it appears in My Tickets',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: Colors.white38,
                    ),
                  ),

                  const SizedBox(height: 20),
                  const _Divider(),
                  const SizedBox(height: 16),

                  // ── Movie name (read-only) ──────────────────────────────
                  _label('Movie'),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _cyan.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.movie_rounded,
                            size: 16, color: _cyan),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.movieTitle,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── Theatre ────────────────────────────────────────────
                  _label('Theatre Name'),
                  const SizedBox(height: 6),
                  _field(
                    controller: _theatreCtrl,
                    hint: 'e.g. PVR Inox Forum Mall',
                    icon: Icons.theater_comedy_rounded,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),

                  const SizedBox(height: 14),

                  // ── Date + Time row ────────────────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Date'),
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: _pickDate,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 13),
                                decoration: BoxDecoration(
                                  color: _card,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _selectedDate != null
                                        ? _cyan.withValues(alpha: 0.5)
                                        : Colors.white12,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_today_rounded,
                                      size: 14,
                                      color: _selectedDate != null
                                          ? _cyan
                                          : Colors.white38,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _selectedDate != null
                                          ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                                          : 'Pick date',
                                      style: GoogleFonts.outfit(
                                        fontSize: 13,
                                        color: _selectedDate != null
                                            ? Colors.white
                                            : Colors.white38,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Time'),
                            const SizedBox(height: 6),
                            _field(
                              controller: _timeCtrl,
                              hint: 'e.g. 7:30 PM',
                              icon: Icons.access_time_rounded,
                              readOnly: true,
                              onTap: _pickTime,
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Required'
                                      : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // ── Seats ──────────────────────────────────────────────
                  _label('Seat(s)'),
                  const SizedBox(height: 6),
                  _field(
                    controller: _seatsCtrl,
                    hint: 'e.g. A5, A6',
                    icon: Icons.event_seat_rounded,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),

                  const SizedBox(height: 14),

                  // ── Amount ─────────────────────────────────────────────
                  _label('Amount Paid (₹)'),
                  const SizedBox(height: 6),
                  _field(
                    controller: _amountCtrl,
                    hint: 'e.g. 600',
                    icon: Icons.currency_rupee_rounded,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),

                  const SizedBox(height: 24),

                  // ── Submit ─────────────────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        disabledBackgroundColor: Colors.transparent,
                      ),
                      child: Ink(
                        decoration: BoxDecoration(
                          gradient: _isSubmitting
                              ? null
                              : const LinearGradient(
                                  colors: [Color(0xFF6C00FF), _cyan],
                                ),
                          color: _isSubmitting ? Colors.white10 : null,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: _isSubmitting
                              ? null
                              : [
                                  BoxShadow(
                                    color: _cyan.withValues(alpha: 0.35),
                                    blurRadius: 18,
                                    spreadRadius: 1,
                                  ),
                                ],
                        ),
                        child: Center(
                          child: _isSubmitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _cyan,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.confirmation_number_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'SAVE TICKET',
                                      style: GoogleFonts.outfit(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      'Ticket will appear in MY TICKETS → Upcoming',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: Colors.white24,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
        text,
        style: GoogleFonts.outfit(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white38,
          letterSpacing: 0.5,
        ),
      );

  Widget _field({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    bool readOnly = false,
    VoidCallback? onTap,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      readOnly: readOnly,
      onTap: onTap,
      style: GoogleFonts.outfit(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.outfit(color: Colors.white24, fontSize: 13),
        prefixIcon: Icon(icon, size: 16, color: _cyan.withValues(alpha: 0.6)),
        filled: true,
        fillColor: _card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _cyan, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _pink),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _pink, width: 1.5),
        ),
        errorStyle: GoogleFonts.outfit(color: _pink, fontSize: 11),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.transparent, Color(0xFF00F0FF), Colors.transparent],
        ),
      ),
    );
  }
}
