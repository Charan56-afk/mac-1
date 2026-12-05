import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_models.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_service.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/best_seats_overlay.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_summary_screen.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/theatre_3d_view.dart';
import 'package:flutter_application_1/widgets/scale_tap.dart';

class SeatSelectionScreen extends StatefulWidget {
  final Map movie;
  final Theatre theatre;
  final ShowtimeSlot slot;
  final String date;

  const SeatSelectionScreen({
    super.key,
    required this.movie,
    required this.theatre,
    required this.slot,
    required this.date,
  });

  @override
  State<SeatSelectionScreen> createState() => _SeatSelectionScreenState();
}

class _SeatSelectionScreenState extends State<SeatSelectionScreen>
    with SingleTickerProviderStateMixin {
  // ── State ──────────────────────────────────────────────────────────────────
  SeatMap? _seatMap;
  bool _isLoading = true;
  String? _error;
  final List<Seat> _selectedSeats = [];
  bool _is3DMode = true;
  bool _showBestSeatsIntro = false;
  late AnimationController _shimmerController;

  // ── Theme ──────────────────────────────────────────────────────────────────
  static const _bg = Color(0xFF050510);
  static const _card = Color(0xFF0F0F22);
  static const _cyan = Color(0xFF10B981);   // Standard: Emerald Jade
  static const _pink = Color(0xFFFF0055);   // Selected: Hot Magenta
  static const _gold = Color(0xFFF59E0B);   // Premium: Champagne Gold
  static const _purple = Color(0xFFA855F7); // Recliner: Royal Orchid

  Color _seatTypeColor(String type) {
    switch (type) {
      case 'premium':
        return _gold;
      case 'recliner':
        return _purple;
      default:
        return _cyan;
    }
  }

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
    _checkFirstTimeBestSeatsIntro();
    _fetchSeats();
  }

  Future<void> _checkFirstTimeBestSeatsIntro() async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool('seen_best_seats_intro') ?? false;
    if (!seen && mounted) {
      await prefs.setBool('seen_best_seats_intro', true);
      if (mounted) setState(() => _showBestSeatsIntro = true);
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  Future<void> _fetchSeats() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final map = await BookingService.getSeatMap(widget.slot.id);
      if (mounted) setState(() => _seatMap = map);
    } catch (_) {
      if (mounted) setState(() => _seatMap = _buildFallbackSeatMap());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  SeatMap _buildFallbackSeatMap() {
    const rowLetters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L'];
    final layout = <SeatRow>[];
    for (int r = 0; r < rowLetters.length; r++) {
      final rowName = rowLetters[r];
      final type = r < 4
          ? 'standard'
          : (r < 9 ? 'premium' : 'recliner');
      final seats = List.generate(18, (c) {
        final col = c + 1;
        final isBooked = (r == 2 && (col == 8 || col == 9 || col == 10)) ||
            (r == 5 && (col == 7 || col == 8 || col == 11)) ||
            (r == 7 && (col == 9 || col == 10)) ||
            (r == 10 && (col == 5 || col == 6));
        return Seat(
          code: '$rowName$col',
          row: rowName,
          col: col,
          type: type,
          isBooked: isBooked,
        );
      });
      layout.add(SeatRow(row: rowName, type: type, seats: seats));
    }
    return SeatMap(
      showtimeId: widget.slot.id,
      date: widget.date,
      time: widget.slot.time,
      price: widget.slot.price,
      layout: layout,
      availableSeats: 206,
      totalSeats: 216,
    );
  }

  void _toggleSeatByCode(String code) {
    final map = _seatMap;
    if (map == null) return;
    for (final row in map.layout) {
      for (final seat in row.seats) {
        if (seat.code == code) {
          _toggleSeat(seat);
          return;
        }
      }
    }
  }

  void _toggleSeat(Seat seat) {
    if (seat.isBooked) return;
    setState(() {
      if (seat.isSelected) {
        seat.isSelected = false;
        _selectedSeats.removeWhere((s) => s.code == seat.code);
      } else {
        if (_selectedSeats.length >= 8) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Max 8 seats per booking',
                style: GoogleFonts.outfit(),
              ),
              backgroundColor: _pink,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          );
          return;
        }
        seat.isSelected = true;
        _selectedSeats.add(seat);
      }
    });
  }

  int get _totalPrice =>
      BookingService.calculateTotal(_selectedSeats, widget.slot.price);

  void _proceedToSummary() {
    if (_selectedSeats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please select at least one seat',
              style: GoogleFonts.outfit()),
          backgroundColor: _pink,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingSummaryScreen(
          movie: widget.movie,
          theatre: widget.theatre,
          slot: widget.slot,
          date: widget.date,
          selectedSeats: List.from(_selectedSeats),
          totalAmount: _totalPrice,
          seatMap: _seatMap!,
        ),
      ),
    );
  }

  // ── UI Builders ────────────────────────────────────────────────────────────

  Widget _buildScreenIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        children: [
          // Glow line
          Container(
            width: 220,
            height: 4,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  _cyan.withValues(alpha: 0.9),
                  _cyan,
                  _cyan.withValues(alpha: 0.9),
                  Colors.transparent,
                ],
              ),
              borderRadius: BorderRadius.circular(2),
              boxShadow: [
                BoxShadow(
                  color: _cyan.withValues(alpha: 0.6),
                  blurRadius: 16,
                  spreadRadius: 2,
                )
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'SCREEN',
            style: GoogleFonts.outfit(
              fontSize: 11,
              letterSpacing: 3,
              color: _cyan.withValues(alpha: 0.6),
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          // Legend
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () => setState(() => _showBestSeatsIntro = true),
                child: _legendItem('Best Seats ⓘ', const Color(0xFF3B82F6)),
              ),
              const SizedBox(width: 14),
              _legendItem('Available', Colors.white),
              const SizedBox(width: 14),
              _legendItem('Selected', _pink),
              const SizedBox(width: 14),
              _legendItem('Booked', Colors.white12),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendItem('Standard', _cyan, showDot: true),
              const SizedBox(width: 16),
              _legendItem('Premium', _gold, showDot: true),
              const SizedBox(width: 16),
              _legendItem('Recliner', _purple, showDot: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem(String label, Color color, {bool showDot = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showDot)
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.3),
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 1.5),
            ),
          )
        else
          Container(
            width: 16,
            height: 12,
            decoration: BoxDecoration(
              color: color == Colors.white12
                  ? Colors.white.withValues(alpha: 0.08)
                  : color == Colors.white
                      ? Colors.white.withValues(alpha: 0.15)
                      : color.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(3),
              border: Border.all(
                  color: color == Colors.white ? Colors.white30 : color,
                  width: 1),
            ),
          ),
        const SizedBox(width: 4),
        Text(label,
            style: GoogleFonts.outfit(fontSize: 10, color: Colors.white38)),
      ],
    );
  }

  Widget _buildSeatGrid() {
    if (_seatMap == null) return const SizedBox();
    return Column(
      children: _seatMap!.layout.map((seatRow) {
        final typeColor = _seatTypeColor(seatRow.type);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              // Row label
              SizedBox(
                width: 24,
                child: Text(
                  seatRow.row,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: typeColor.withValues(alpha: 0.6),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: 4),
              // Seats (FittedBox prevents horizontal overflow on narrow screens)
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: seatRow.seats.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final seat = entry.value;
                    final best = isBestSeat(seat, _seatMap!);
                    const bestBlue = Color(0xFF3B82F6);
                    final seatColor = best ? bestBlue : typeColor;

                    // Center aisle gap
                    final isAfterAisle = idx == (seatRow.seats.length ~/ 2);

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isAfterAisle) const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => _toggleSeat(seat),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 22,
                            height: 20,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              color: seat.isBooked
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : seat.isSelected
                                      ? _pink
                                      : best
                                          ? bestBlue.withValues(alpha: 0.34)
                                          : seatColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: seat.isBooked
                                    ? Colors.white12
                                    : seat.isSelected
                                        ? _pink
                                        : best
                                            ? bestBlue
                                            : seatColor.withValues(alpha: 0.45),
                                width: (seat.isSelected || best) ? 1.4 : 1,
                              ),
                              boxShadow: seat.isSelected
                                  ? [
                                      BoxShadow(
                                        color: _pink.withValues(alpha: 0.55),
                                        blurRadius: 6,
                                        spreadRadius: 0,
                                      )
                                    ]
                                  : best
                                      ? [
                                          BoxShadow(
                                            color: bestBlue.withValues(alpha: 0.38),
                                            blurRadius: 5,
                                          )
                                        ]
                                      : null,
                            ),
                            child: seat.isBooked
                                ? Center(
                                    child: Icon(
                                      Icons.close,
                                      size: 10,
                                      color: Colors.white.withValues(alpha: 0.15),
                                    ),
                                  )
                                : Center(
                                    child: Text(
                                      '${seat.col}',
                                      style: GoogleFonts.outfit(
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold,
                                        color: seat.isSelected
                                            ? (seat.type == 'recliner'
                                                ? Colors.white
                                                : Colors.black)
                                            : typeColor,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                  ),
                ),
              ),
              // Row label (right side)
              SizedBox(
                width: 24,
                child: Text(
                  seatRow.row,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: typeColor.withValues(alpha: 0.6),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSeatTypeLabels() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildPriceTag('STANDARD', '₹${widget.slot.price['standard']}', _cyan, 'A–D'),
          _buildPriceTag('PREMIUM', '₹${widget.slot.price['premium']}', _gold, 'E–H'),
          _buildPriceTag('RECLINER', '₹${widget.slot.price['recliner']}', _purple, 'I–L'),
        ],
      ),
    );
  }

  Widget _buildPriceTag(
      String label, String price, Color color, String rows) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(label,
              style: GoogleFonts.outfit(
                  fontSize: 9,
                  color: color,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1)),
          const SizedBox(height: 2),
          Text(price,
              style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: Colors.white,
                  fontWeight: FontWeight.w900)),
          Text('Rows $rows',
              style:
                  GoogleFonts.outfit(fontSize: 9, color: Colors.white38)),
        ],
      ),
    );
  }

  Widget _buildBottomTray() {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: _selectedSeats.isEmpty ? 0 : (isLandscape ? 66 : 108),
      decoration: const BoxDecoration(
        color: _card,
        border: Border(top: BorderSide(color: Colors.white10)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: _selectedSeats.isEmpty
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: 20, vertical: isLandscape ? 6 : 10),
                child: Row(
                  children: [
                    // Seat info
                    Expanded(
                      child: isLandscape
                          ? Row(
                              children: [
                                Text(
                                  '${_selectedSeats.length} Seat${_selectedSeats.length > 1 ? 's' : ''}: ',
                                  style: GoogleFonts.outfit(
                                    fontSize: 13,
                                    color: Colors.white54,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    _selectedSeats.map((s) => s.code).join(', '),
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${_selectedSeats.length} Seat${_selectedSeats.length > 1 ? 's' : ''} Selected',
                                  style: GoogleFonts.outfit(
                                    fontSize: 13,
                                    color: Colors.white54,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _selectedSeats.map((s) => s.code).join(', '),
                                  style: GoogleFonts.outfit(
                                    fontSize: 15,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: 16),
                    // Price + proceed button (side-by-side in landscape so it never overflows)
                    if (isLandscape) ...[
                      Text(
                        '₹$_totalPrice',
                        style: GoogleFonts.outfit(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: _cyan,
                        ),
                      ),
                      const SizedBox(width: 12),
                      ScaleTap(
                        onTap: _proceedToSummary,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 8),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [_cyan, Color(0xFF0099BB)],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'PROCEED →',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Colors.black,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ] else
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '₹$_totalPrice',
                            style: GoogleFonts.outfit(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: _cyan,
                            ),
                          ),
                          const SizedBox(height: 4),
                          ScaleTap(
                            onTap: _proceedToSummary,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 24, vertical: 9),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [_cyan, Color(0xFF0099BB)],
                                ),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: _cyan.withValues(alpha: 0.4),
                                    blurRadius: 12,
                                    spreadRadius: 1,
                                  )
                                ],
                              ),
                              child: Text(
                                'PROCEED →',
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.black,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return Column(
      children: List.generate(
        12,
        (rowIdx) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 16),
          child: Row(
            children: [
              const SizedBox(width: 28),
              ...List.generate(
                12,
                (_) => AnimatedBuilder(
                  animation: _shimmerController,
                  builder: (context, child) {
                    final shimmer = _shimmerController.value;
                    return Container(
                      width: 22,
                      height: 20,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          Colors.white.withValues(alpha: 0.04),
                          Colors.white.withValues(alpha: 0.10),
                          shimmer,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final is3DLandscape = _is3DMode &&
        MediaQuery.of(context).orientation == Orientation.landscape;

    return Scaffold(
      backgroundColor: _bg,
      appBar: is3DLandscape
          ? null
          : AppBar(
        backgroundColor: _bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.theatre.name,
              style: GoogleFonts.outfit(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              '${widget.slot.time}  •  ${widget.date}  •  ${widget.slot.format}',
              style: GoogleFonts.outfit(fontSize: 11, color: Colors.white38),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: GestureDetector(
              onTap: () => setState(() => _showBestSeatsIntro = true),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF3B82F6)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.auto_awesome_rounded,
                        color: Color(0xFF60A5FA), size: 13),
                    const SizedBox(width: 4),
                    Text(
                      'Best Seats',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF93C5FD),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: () => setState(() => _is3DMode = !_is3DMode),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  gradient: _is3DMode
                      ? const LinearGradient(colors: [_cyan, _purple])
                      : null,
                  color: _is3DMode
                      ? null
                      : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _is3DMode ? _cyan : Colors.white24,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _is3DMode
                          ? Icons.view_in_ar_rounded
                          : Icons.grid_view_rounded,
                      color: _is3DMode ? Colors.black : Colors.white,
                      size: 15,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _is3DMode ? '3D Hall' : '2D Map',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: _is3DMode ? Colors.black : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Price categories
              if (!is3DLandscape) _buildSeatTypeLabels(),

              // Seat view (3D Theatre or 2D Grid)
              Expanded(
                child: _error != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline,
                                color: _pink, size: 48),
                            const SizedBox(height: 12),
                            Text('Failed to load seats',
                                style: GoogleFonts.outfit(
                                    color: Colors.white54, fontSize: 16)),
                            TextButton(
                              onPressed: _fetchSeats,
                              child: Text('Retry',
                                  style: GoogleFonts.outfit(color: _cyan)),
                            )
                          ],
                        ),
                      )
                    : _is3DMode && !_isLoading && _seatMap != null
                        ? Theatre3DView(
                            movie: widget.movie,
                            seatMap: _seatMap!,
                            onSeatToggled: _toggleSeatByCode,
                            onShowBestSeats: () =>
                                setState(() => _showBestSeatsIntro = true),
                          )
                        : InteractiveViewer(
                            minScale: 1.0,
                            maxScale: 3.0,
                            boundaryMargin: const EdgeInsets.all(20),
                            child: SingleChildScrollView(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Column(
                                children: [
                                  _buildScreenIndicator(),
                                  _isLoading
                                      ? _buildLoadingSkeleton()
                                      : _buildSeatGrid(),
                                  const SizedBox(height: 20),
                                ],
                              ),
                            ),
                          ),
              ),

              // Bottom tray
              _buildBottomTray(),
            ],
          ),
          if (_showBestSeatsIntro && !_isLoading && _seatMap != null)
            BestSeatsIntroOverlay(
              onDismiss: () {
                if (mounted) setState(() => _showBestSeatsIntro = false);
              },
            ),
        ],
      ),
    );
  }
}
