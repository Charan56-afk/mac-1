// Data models for the ticket booking system

class Theatre {
  final String id;
  final String name;
  final String location;
  final String city;
  final String area;
  final List<String> screens;
  final List<String> facilities;
  final double rating;

  Theatre({
    required this.id,
    required this.name,
    required this.location,
    required this.city,
    this.area = '',
    this.screens = const [],
    this.facilities = const [],
    this.rating = 4.0,
  });

  factory Theatre.fromJson(Map<String, dynamic> json) => Theatre(
        id: json['_id']?.toString() ?? '',
        name: json['name'] ?? 'Unknown Theatre',
        location: json['location'] ?? '',
        city: json['city'] ?? '',
        area: json['area'] ?? '',
        screens: List<String>.from(json['screens'] ?? []),
        facilities: List<String>.from(json['facilities'] ?? []),
        rating: (json['rating'] ?? 4.0).toDouble(),
      );
}

class ShowtimeSlot {
  final String id;
  final String time;
  final Map<String, int> price;
  final int availableSeats;
  final int totalSeats;
  final String language;
  final String format;

  ShowtimeSlot({
    required this.id,
    required this.time,
    required this.price,
    required this.availableSeats,
    required this.totalSeats,
    this.language = 'Telugu',
    this.format = '2D',
  });

  factory ShowtimeSlot.fromJson(Map<String, dynamic> json) => ShowtimeSlot(
        id: json['_id']?.toString() ?? '',
        time: json['time'] ?? '',
        price: Map<String, int>.from(
          (json['price'] as Map?)?.map((k, v) => MapEntry(k, (v as num).toInt())) ?? {},
        ),
        availableSeats: json['availableSeats'] ?? 0,
        totalSeats: json['totalSeats'] ?? 144,
        language: json['language'] ?? 'Telugu',
        format: json['format'] ?? '2D',
      );
}

class TheatreShowtimes {
  final Theatre theatre;
  final List<ShowtimeSlot> showtimes;

  TheatreShowtimes({required this.theatre, required this.showtimes});

  factory TheatreShowtimes.fromJson(Map<String, dynamic> json) =>
      TheatreShowtimes(
        theatre: Theatre.fromJson(json['theatre'] ?? {}),
        showtimes: (json['showtimes'] as List? ?? [])
            .map((s) => ShowtimeSlot.fromJson(s))
            .toList(),
      );
}

class Seat {
  final String code;
  final String row;
  final int col;
  final String type; // standard, premium, recliner
  final bool isBooked;
  bool isSelected;

  Seat({
    required this.code,
    required this.row,
    required this.col,
    required this.type,
    required this.isBooked,
    this.isSelected = false,
  });

  factory Seat.fromJson(Map<String, dynamic> json) => Seat(
        code: json['code'] ?? '',
        row: json['row'] ?? '',
        col: json['col'] ?? 0,
        type: json['type'] ?? 'standard',
        isBooked: json['isBooked'] ?? false,
      );
}

class SeatRow {
  final String row;
  final String type;
  final List<Seat> seats;

  SeatRow({required this.row, required this.type, required this.seats});

  factory SeatRow.fromJson(Map<String, dynamic> json) => SeatRow(
        row: json['row'] ?? '',
        type: json['type'] ?? 'standard',
        seats: (json['seats'] as List? ?? []).map((s) => Seat.fromJson(s)).toList(),
      );
}

class SeatMap {
  final String showtimeId;
  final String date;
  final String time;
  final Map<String, int> price;
  final List<SeatRow> layout;
  final int availableSeats;
  final int totalSeats;

  SeatMap({
    required this.showtimeId,
    required this.date,
    required this.time,
    required this.price,
    required this.layout,
    required this.availableSeats,
    required this.totalSeats,
  });

  factory SeatMap.fromJson(Map<String, dynamic> json) => SeatMap(
        showtimeId: json['showtimeId']?.toString() ?? '',
        date: json['date'] ?? '',
        time: json['time'] ?? '',
        price: Map<String, int>.from(
          (json['price'] as Map?)?.map((k, v) => MapEntry(k, (v as num).toInt())) ?? {},
        ),
        layout: (json['layout'] as List? ?? []).map((r) => SeatRow.fromJson(r)).toList(),
        availableSeats: json['availableSeats'] ?? 0,
        totalSeats: json['totalSeats'] ?? 144,
      );
}

class Booking {
  final String id;
  final String userId;
  final String movieId;
  final String movieTitle;
  final String moviePoster;
  final String showtimeId;
  final String theatreId;
  final String theatreName;
  final String date;
  final String time;
  final List<String> seats;
  final int totalAmount;
  final String paymentId;
  final String status;
  final DateTime createdAt;

  Booking({
    required this.id,
    required this.userId,
    required this.movieId,
    required this.movieTitle,
    required this.moviePoster,
    required this.showtimeId,
    required this.theatreId,
    required this.theatreName,
    required this.date,
    required this.time,
    required this.seats,
    required this.totalAmount,
    required this.paymentId,
    required this.status,
    required this.createdAt,
  });

  bool get isUpcoming {
    try {
      final bookingDate = DateTime.parse(date);
      return bookingDate.isAfter(DateTime.now().subtract(const Duration(hours: 3)));
    } catch (_) {
      return false;
    }
  }

  factory Booking.fromJson(Map<String, dynamic> json) => Booking(
        id: json['_id']?.toString() ?? '',
        userId: json['userId'] ?? '',
        movieId: json['movieId'] ?? '',
        movieTitle: json['movieTitle'] ?? 'Unknown Movie',
        moviePoster: json['moviePoster'] ?? '',
        showtimeId: json['showtimeId']?.toString() ?? '',
        theatreId: json['theatreId']?.toString() ?? '',
        theatreName: json['theatreName'] ?? 'Unknown Theatre',
        date: json['date'] ?? '',
        time: json['time'] ?? '',
        seats: List<String>.from(json['seats'] ?? []),
        totalAmount: (json['totalAmount'] ?? 0).toInt(),
        paymentId: json['paymentId'] ?? '',
        status: json['status'] ?? 'confirmed',
        createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'userId': userId,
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
        'status': status,
      };
}
