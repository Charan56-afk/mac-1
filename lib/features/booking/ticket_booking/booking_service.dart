import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_application_1/core/constants.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_models.dart';

class BookingService {
  static const String _userId = 'Mobile_User_1';
  static String get userId => _userId;

  // ── Showtimes ──────────────────────────────────────────────────────────────

  /// Fetch showtimes for a movie on a specific date
  static Future<List<TheatreShowtimes>> getShowtimes({
    required String movieId,
    required String date,
  }) async {
    final uri = Uri.parse(
        '${AppConstants.showtimes}?movieId=$movieId&date=$date');
    final response = await http.get(uri);
    if (response.statusCode == 200) {
      final List data = json.decode(response.body);
      return data.map((e) => TheatreShowtimes.fromJson(e)).toList();
    }
    throw Exception('Failed to load showtimes: ${response.statusCode}');
  }

  /// Fetch seat map for a showtime
  static Future<SeatMap> getSeatMap(String showtimeId) async {
    final uri = Uri.parse('${AppConstants.showtimes}/$showtimeId/seats');
    final response = await http.get(uri);
    if (response.statusCode == 200) {
      return SeatMap.fromJson(json.decode(response.body));
    }
    throw Exception('Failed to load seat map: ${response.statusCode}');
  }

  // ── Bookings ───────────────────────────────────────────────────────────────

  /// Create a booking after payment
  static Future<Booking> createBooking({
    required String movieId,
    required String movieTitle,
    required String moviePoster,
    required String showtimeId,
    required String theatreId,
    required String theatreName,
    required String date,
    required String time,
    required List<String> seats,
    required int totalAmount,
    String paymentId = 'TEST_MODE',
  }) async {
    final uri = Uri.parse(AppConstants.bookings);
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'userId': _userId,
        'movieId': movieId,
        'movieTitle': movieTitle,
        'moviePoster': moviePoster,
        'showtimeId': showtimeId,
        'theatreId': theatreId,
        'theatreName': theatreName,
        'date': date,
        'time': time,
        'seats': seats,
        'totalAmount': totalAmount,
        'paymentId': paymentId,
      }),
    );
    if (response.statusCode == 201) {
      return Booking.fromJson(json.decode(response.body));
    }
    final err = json.decode(response.body);
    throw Exception(err['message'] ?? 'Failed to create booking');
  }

  /// Get all bookings for the current user
  static Future<List<Booking>> getMyBookings() async {
    final uri = Uri.parse('${AppConstants.bookings}?userId=$_userId');
    final response = await http.get(uri);
    if (response.statusCode == 200) {
      final List data = json.decode(response.body);
      return data.map((e) => Booking.fromJson(e)).toList();
    }
    throw Exception('Failed to load bookings');
  }

  /// Get single booking by id
  static Future<Booking> getBooking(String id) async {
    final uri = Uri.parse('${AppConstants.bookings}/$id');
    final response = await http.get(uri);
    if (response.statusCode == 200) {
      return Booking.fromJson(json.decode(response.body));
    }
    throw Exception('Booking not found');
  }

  /// Cancel a booking
  static Future<void> cancelBooking(String id) async {
    final uri = Uri.parse('${AppConstants.bookings}/$id');
    final response = await http.delete(uri);
    if (response.statusCode != 200) {
      throw Exception('Failed to cancel booking');
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  /// Calculate total price for selected seats given price map and seat types
  static int calculateTotal(
    List<Seat> selectedSeats,
    Map<String, int> price,
  ) {
    int total = 0;
    for (final seat in selectedSeats) {
      total += price[seat.type] ?? 150;
    }
    return total;
  }
}
