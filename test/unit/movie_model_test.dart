import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/movies/movie_model.dart';

void main() {
  group('Movie Model Unit Tests', () {
    test('fromJson parses valid map correctly', () {
      final json = {
        'movieTitle': 'Inception',
        'releaseYear': '2010',
        'rating': 8.8,
        'posterUrl': 'https://example.com/poster.jpg',
        'genre': 'Sci-Fi',
        'synopsis': 'A thief who steals corporate secrets...',
        'budget': '\$160M',
        'boxOffice': '\$836M',
        'ottPlatform': 'Netflix',
        'isStreaming': true,
        'cast': ['Leonardo DiCaprio', 'Joseph Gordon-Levitt'],
        'likes': 1500,
        'commentsList': ['Great movie!'],
      };

      final movie = Movie.fromJson(json);

      expect(movie.movieTitle, 'Inception');
      expect(movie.releaseYear, '2010');
      expect(movie.rating, 8.8);
      expect(movie.genre, 'Sci-Fi');
      expect(movie.isStreaming, isTrue);
      expect(movie.likes, 1500);
      expect(movie.cast.length, 2);
    });

    test('fromJson provides safe fallbacks for missing/null values', () {
      final json = <String, dynamic>{};

      final movie = Movie.fromJson(json);

      expect(movie.movieTitle, 'Unknown Title');
      expect(movie.releaseYear, 'Year Unknown');
      expect(movie.rating, 0.0);
      expect(movie.genre, 'General');
      expect(movie.isStreaming, isFalse);
      expect(movie.likes, 0);
      expect(movie.cast, isEmpty);
    });

    test('toJson returns accurate map representation', () {
      final movie = Movie(
        movieTitle: 'Interstellar',
        releaseYear: '2014',
        rating: 8.7,
        posterUrl: 'https://example.com/interstellar.jpg',
        genre: 'Sci-Fi',
        synopsis: 'A team of explorers travel through a wormhole...',
        budget: '\$165M',
        boxOffice: '\$773M',
        ottPlatform: 'Prime Video',
        isStreaming: true,
        cast: ['Matthew McConaughey'],
        likes: 2000,
        commentsList: [],
      );

      final json = movie.toJson();

      expect(json['movieTitle'], 'Interstellar');
      expect(json['releaseYear'], '2014');
      expect(json['rating'], 8.7);
      expect(json['ottPlatform'], 'Prime Video');
      expect(json['likes'], 2000);
    });
  });
}
