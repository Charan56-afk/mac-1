import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_application_1/features/movies/movie_info_screen.dart';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/services/http_cache_service.dart';
import 'package:flutter_application_1/widgets/shimmer_loader.dart';
import 'package:flutter_application_1/widgets/screen_state_mixin.dart';
import 'package:flutter_application_1/widgets/cine_share_sheet.dart';
import 'package:flutter_application_1/widgets/cine_custom_share_icon.dart';

// ─── Genre icons & emoji map ─────────────────────────────────────────────────
const _genreEmoji = {
  'Action':   '⚔️',
  'Comedy':   '😂',
  'Drama':    '🏆',
  'Romance':  '❤️',
  'Horror':   '👻',
  'Thriller': '🔍',
  'Sci-Fi':   '🚀',
};

// Section titles per genre
Map<String, List<String>> _genreSections = {
  'Action':   ['🔥 Blockbuster Hits', '💥 Mass Entertainers', '⚔️ Classic Action'],
  'Comedy':   ['😂 Laugh Riots', '🎭 Comedy-Drama Gems', '🤣 Fan Favorites'],
  'Drama':    ['🏆 Award Winners', '💎 Hidden Gems', '🎬 Must Watch Dramas'],
  'Romance':  ['❤️ Iconic Love Stories', '💕 Feel-Good Romance', '🌹 Classic Telugu Romance'],
  'Horror':   ['👻 Spine-Chilling Hits', '🎃 Horror Comedy', '💀 Supernatural Thrillers'],
  'Thriller': ['🔍 Mind-Bending Thrillers', '🕵️ Crime Thrillers', '🎯 Spy & Action Thrillers'],
  'Sci-Fi':   ['🚀 Futuristic Epics', '⚡ Sci-Fi Classics', '🌌 Visual Spectacles'],
};

Map<String, List<String>> _subGenres = {
  'Action':   ['All', 'Mass', 'Martial Arts', 'War', 'Spy'],
  'Comedy':   ['All', 'Slapstick', 'Dark Comedy', 'Satire', 'Rom-Com'],
  'Drama':    ['All', 'Family', 'Social', 'Period', 'Biopic'],
  'Romance':  ['All', 'Love Story', 'Rom-Com', 'Tragic', 'Musical'],
  'Horror':   ['All', 'Supernatural', 'Horror-Comedy', 'Psychological', 'Gothic'],
  'Thriller': ['All', 'Crime', 'Mystery', 'Spy', 'Psychological'],
  'Sci-Fi':   ['All', 'Time Travel', 'Dystopian', 'Mythology', 'Space'],
};

// ─── Main Screen ─────────────────────────────────────────────────────────────
class GenreMoviesScreen extends StatefulWidget {
  final String genreName;
  final Color genreColor;
  final VoidCallback? onBackPressed;

  const GenreMoviesScreen({
    super.key,
    required this.genreName,
    required this.genreColor,
    this.onBackPressed,
  });

  @override
  State<GenreMoviesScreen> createState() => _GenreMoviesScreenState();
}

class _GenreMoviesScreenState extends State<GenreMoviesScreen>
    with ScreenStateMixin {
  int _selectedChipIndex = 0;
  List<Map<String, dynamic>> _movies = [];
  List<Map<String, dynamic>> _cachedSorted = [];

  @override
  void initState() {
    super.initState();
    _fetchGenreMovies();
  }

  Future<void> _fetchGenreMovies() async {
    await handleApiState(
      cacheKey: 'genre_movies_${widget.genreName}',
      fetchData: () => HttpCacheService.get(
        Uri.parse('$baseUrl/api/genre-movies?genre=${widget.genreName}')),
      onDataParsed: (data) {
        if (data is List) _movies = List<Map<String, dynamic>>.from(data);
      },
    );
  }

  List<String> get _sections =>
      _genreSections[widget.genreName] ??
      ['🎬 Top Picks', '💎 Hidden Gems', '🔥 Trending'];

  List<String> get _chips =>
      _subGenres[widget.genreName] ?? ['All', 'Popular', 'New', 'Classic'];

  List<Map<String, dynamic>> _filterMovies(List<Map<String, dynamic>> movies) {
    final list = movies.isEmpty ? _getFallbackMoviesForGenre(widget.genreName) : movies;
    if (_selectedChipIndex == 0) return list;
    final chips = _chips;
    if (_selectedChipIndex >= chips.length) return list;
    final sub = chips[_selectedChipIndex];
    return list.where((m) {
      final subs = m['subGenre'] as List<dynamic>?;
      if (subs == null) {
        final g = (m['genre'] ?? '').toString().toLowerCase();
        final tags = (m['tags'] ?? '').toString().toLowerCase();
        return g.contains(sub.toLowerCase()) || tags.contains(sub.toLowerCase());
      }
      return subs.any((s) => s.toString().toLowerCase() == sub.toLowerCase() || sub == 'All');
    }).toList();
  }

  List<Map<String, dynamic>> _getFallbackMoviesForGenre(String genre) {
    final Map<String, List<Map<String, dynamic>>> fallbackMap = {
      'Action': [
        {
          '_id': 'action_1',
          'title': 'RRR',
          'genre': 'Action',
          'subGenre': ['All', 'Mass', 'War', 'Spy'],
          'rating': '9.2',
          'year': '2022',
          'image': 'https://res.cloudinary.com/do8vmbj7b/image/upload/v1738238474/rrr_poster.jpg',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
          'tags': 'Action • Period • Blockbuster • Mass',
          'desc': 'A tale of two Indian revolutionaries and their fight against the British Raj in the 1920s.',
          'budget': '₹550Cr',
          'boxOffice': '₹1387Cr',
          'cast': ['NTR Jr', 'Ram Charan', 'Alia Bhatt', 'Ajay Devgn'],
          'likes': 12450,
          'trailerViews': '8.5M',
          'featured': true,
        },
        {
          '_id': 'action_2',
          'title': 'Pushpa 2: The Rule',
          'genre': 'Action',
          'subGenre': ['All', 'Mass', 'Crime', 'War'],
          'rating': '9.4',
          'year': '2024',
          'image': 'https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
          'tags': 'Action • Mass • Crime',
          'desc': 'Pushpa Raj expands his red sandalwood empire while clashing with SP Bhanwar Singh Shekhawat.',
          'budget': '₹400Cr',
          'boxOffice': '₹1500Cr+',
          'cast': ['Allu Arjun', 'Rashmika Mandanna', 'Fahadh Faasil'],
          'likes': 18900,
          'trailerViews': '12.0M',
          'featured': true,
        },
        {
          '_id': 'action_3',
          'title': 'Devara: Part 1',
          'genre': 'Action',
          'subGenre': ['All', 'Mass', 'Sea Action', 'Spy'],
          'rating': '8.9',
          'year': '2024',
          'image': 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4',
          'tags': 'Action • Sea Action • Mass',
          'desc': 'An epic action saga set across coastal lands, following Devara as he protects his people.',
          'budget': '₹300Cr',
          'boxOffice': '₹500Cr+',
          'cast': ['NTR Jr', 'Janhvi Kapoor', 'Saif Ali Khan'],
          'likes': 9800,
          'trailerViews': '6.5M',
          'featured': false,
        },
        {
          '_id': 'action_4',
          'title': 'Salaar: Part 1',
          'genre': 'Action',
          'subGenre': ['All', 'Mass', 'Spy', 'War'],
          'rating': '9.0',
          'year': '2023',
          'image': 'https://images.unsplash.com/photo-1574375927938-d5a98e8ffe85?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4',
          'tags': 'Action • Dark Action • Mass',
          'desc': 'A gang leader tries to keep a promise made to his dying friend in the ruthless city of Khansaar.',
          'budget': '₹270Cr',
          'boxOffice': '₹715Cr',
          'cast': ['Prabhas', 'Prithviraj Sukumaran', 'Shruti Haasan'],
          'likes': 14200,
          'trailerViews': '9.2M',
          'featured': false,
        },
        {
          '_id': 'action_5',
          'title': 'Baahubali 2',
          'genre': 'Action',
          'subGenre': ['All', 'War', 'Mass', 'Martial Arts'],
          'rating': '9.5',
          'year': '2017',
          'image': 'https://images.unsplash.com/photo-1533929736458-ca588d08c8be?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4',
          'tags': 'Action • Epic • All-Time Blockbuster',
          'desc': 'Shiva discovers his heritage and seeks vengeance against Bhallaladeva.',
          'budget': '₹250Cr',
          'boxOffice': '₹1810Cr',
          'cast': ['Prabhas', 'Rana Daggubati', 'Anushka Shetty'],
          'likes': 24000,
          'trailerViews': '15.0M',
          'featured': true,
        },
        {
          '_id': 'action_6',
          'title': 'Saripodhaa Sanivaaram',
          'genre': 'Action',
          'subGenre': ['All', 'Mass', 'Vigilante'],
          'rating': '8.8',
          'year': '2024',
          'image': 'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4',
          'tags': 'Action • Vigilante • Thriller',
          'desc': 'Surya controls his anger six days a week, unleashing it on Saturdays.',
          'budget': '₹90Cr',
          'boxOffice': '₹100Cr+',
          'cast': ['Nani', 'SJ Suryah', 'Priyanka Mohan'],
          'likes': 7600,
          'trailerViews': '4.1M',
          'featured': false,
        },
      ],
      'Sci-Fi': [
        {
          '_id': 'scifi_1',
          'title': 'Kalki 2898 AD',
          'genre': 'Sci-Fi',
          'subGenre': ['All', 'Mythology', 'Space', 'Dystopian'],
          'rating': '9.3',
          'year': '2024',
          'image': 'https://res.cloudinary.com/do8vmbj7b/image/upload/v1738238474/kalki_poster_xozkz4.jpg',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
          'tags': 'Sci-Fi • Mythology • Dystopian',
          'desc': 'In a post-apocalyptic world 2898 AD, Ashwatthama protects Sum-80.',
          'budget': '₹600Cr',
          'boxOffice': '₹1100Cr',
          'cast': ['Prabhas', 'Amitabh Bachchan', 'Kamal Haasan', 'Deepika Padukone'],
          'likes': 21500,
          'trailerViews': '14.0M',
          'featured': true,
        },
        {
          '_id': 'scifi_2',
          'title': 'HanuMan',
          'genre': 'Sci-Fi',
          'subGenre': ['All', 'Mythology', 'Superhero', 'Space'],
          'rating': '9.1',
          'year': '2024',
          'image': 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/SubaruOutbackOnTheLoose.mp4',
          'tags': 'Sci-Fi • Superhero • Fantasy',
          'desc': 'An ordinary young man gets the superpower of Lord Hanuman.',
          'budget': '₹40Cr',
          'boxOffice': '₹350Cr',
          'cast': ['Teja Sajja', 'Amritha Aiyer', 'Varalaxmi Sarathkumar'],
          'likes': 16400,
          'trailerViews': '9.8M',
          'featured': true,
        },
        {
          '_id': 'scifi_3',
          'title': 'Eega',
          'genre': 'Sci-Fi',
          'subGenre': ['All', 'Dystopian', 'Space'],
          'rating': '9.0',
          'year': '2012',
          'image': 'https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/WeAreGoingOnBullrun.mp4',
          'tags': 'Fantasy • Revenge • Classic',
          'desc': 'A murdered man is reincarnated as a housefly and seeks revenge on his killer.',
          'budget': '₹30Cr',
          'boxOffice': '₹130Cr',
          'cast': ['Nani', 'Sudeep', 'Samantha Ruth Prabhu'],
          'likes': 11200,
          'trailerViews': '5.4M',
          'featured': false,
        },
        {
          '_id': 'scifi_4',
          'title': 'Aditya 369',
          'genre': 'Sci-Fi',
          'subGenre': ['All', 'Time Travel', 'Dystopian'],
          'rating': '8.8',
          'year': '1991',
          'image': 'https://images.unsplash.com/photo-1451187580459-43490279c0fa?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/WhatCarCanYouGetForAGrand.mp4',
          'tags': 'Sci-Fi • Time Travel • Classic',
          'desc': 'Two youngsters travel through time using a time machine.',
          'budget': '₹1.5Cr',
          'boxOffice': '₹9Cr',
          'cast': ['Balakrishna', 'Mohini', 'Amrish Puri'],
          'likes': 8300,
          'trailerViews': '3.2M',
          'featured': false,
        },
      ],
      'Comedy': [
        {
          '_id': 'comedy_1',
          'title': 'Tillu Square',
          'genre': 'Comedy',
          'subGenre': ['All', 'Rom-Com', 'Slapstick'],
          'rating': '9.0',
          'year': '2024',
          'image': 'https://images.unsplash.com/photo-1517604931442-7e0c8ed2963c?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
          'tags': 'Comedy • Rom-Com • Blockbuster',
          'desc': 'Tillu finds himself caught in another wild murder mystery.',
          'budget': '₹40Cr',
          'boxOffice': '₹130Cr',
          'cast': ['Siddhu Jonnalagadda', 'Anupama Parameswaran'],
          'likes': 13500,
          'trailerViews': '7.8M',
          'featured': true,
        },
        {
          '_id': 'comedy_2',
          'title': 'DJ Tillu',
          'genre': 'Comedy',
          'subGenre': ['All', 'Dark Comedy', 'Slapstick'],
          'rating': '8.9',
          'year': '2022',
          'image': 'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
          'tags': 'Comedy • Cult Classic',
          'desc': 'A flamboyant local DJ gets entangled in a crime mess.',
          'budget': '₹8Cr',
          'boxOffice': '₹30Cr',
          'cast': ['Siddhu Jonnalagadda', 'Neha Shetty'],
          'likes': 12100,
          'trailerViews': '6.4M',
          'featured': false,
        },
        {
          '_id': 'comedy_3',
          'title': 'Jathi Ratnalu',
          'genre': 'Comedy',
          'subGenre': ['All', 'Slapstick', 'Satire'],
          'rating': '8.7',
          'year': '2021',
          'image': 'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4',
          'tags': 'Comedy • Slapstick • Super Hit',
          'desc': 'Three happy-go-lucky friends in Hyderabad get framed in a murder case.',
          'budget': '₹4Cr',
          'boxOffice': '₹70Cr',
          'cast': ['Naveen Polishetty', 'Priyadarshi', 'Rahul Ramakrishna'],
          'likes': 9900,
          'trailerViews': '5.1M',
          'featured': false,
        },
      ],
      'Romance': [
        {
          '_id': 'romance_1',
          'title': 'Sitaramam',
          'genre': 'Romance',
          'subGenre': ['All', 'Love Story', 'Period', 'Musical'],
          'rating': '9.4',
          'year': '2022',
          'image': 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4',
          'tags': 'Romance • Period • Classic',
          'desc': 'An orphan soldier Ram receives letters from Sita, starting a timeless love story.',
          'budget': '₹30Cr',
          'boxOffice': '₹105Cr',
          'cast': ['Dulquer Salmaan', 'Mrunal Thakur', 'Rashmika Mandanna'],
          'likes': 19500,
          'trailerViews': '11.0M',
          'featured': true,
        },
        {
          '_id': 'romance_2',
          'title': 'Hi Nanna',
          'genre': 'Romance',
          'subGenre': ['All', 'Love Story', 'Musical'],
          'rating': '9.2',
          'year': '2023',
          'image': 'https://images.unsplash.com/photo-1517604931442-7e0c8ed2963c?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4',
          'tags': 'Romance • Family • Emotional',
          'desc': 'A single father and his young daughter form a profound bond with Yashna.',
          'budget': '₹45Cr',
          'boxOffice': '₹75Cr',
          'cast': ['Nani', 'Mrunal Thakur', 'Baby Kiara Khanna'],
          'likes': 14800,
          'trailerViews': '8.2M',
          'featured': true,
        },
        {
          '_id': 'romance_3',
          'title': 'Geetha Govindam',
          'genre': 'Romance',
          'subGenre': ['All', 'Rom-Com', 'Love Story'],
          'rating': '8.9',
          'year': '2018',
          'image': 'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/SubaruOutbackOnTheLoose.mp4',
          'tags': 'Romance • Rom-Com • Blockbuster',
          'desc': 'An innocent lecturer gets misunderstood as a rogue by Geetha.',
          'budget': '₹5Cr',
          'boxOffice': '₹130Cr',
          'cast': ['Vijay Deverakonda', 'Rashmika Mandanna'],
          'likes': 16200,
          'trailerViews': '9.5M',
          'featured': false,
        },
      ],
      'Drama': [
        {
          '_id': 'drama_1',
          'title': 'Jersey',
          'genre': 'Drama',
          'subGenre': ['All', 'Sports', 'Biopic', 'Family'],
          'rating': '9.3',
          'year': '2019',
          'image': 'https://images.unsplash.com/photo-1533929736458-ca588d08c8be?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
          'tags': 'Drama • Sports • Inspirational',
          'desc': 'A failed cricketer returns to cricket in his late 30s to buy a Ranji jersey.',
          'budget': '₹25Cr',
          'boxOffice': '₹50Cr',
          'cast': ['Nani', 'Shraddha Srinath', 'Sathyaraj'],
          'likes': 17800,
          'trailerViews': '8.9M',
          'featured': true,
        },
        {
          '_id': 'drama_2',
          'title': 'Ala Vaikunthapurramuloo',
          'genre': 'Drama',
          'subGenre': ['All', 'Family', 'Social'],
          'rating': '9.1',
          'year': '2020',
          'image': 'https://images.unsplash.com/photo-1574375927938-d5a98e8ffe85?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/WeAreGoingOnBullrun.mp4',
          'tags': 'Drama • Family • All-Time Blockbuster',
          'desc': 'Bantu grows up in a middle-class home, unaware that he was swapped at birth.',
          'budget': '₹100Cr',
          'boxOffice': '₹280Cr',
          'cast': ['Allu Arjun', 'Pooja Hegde', 'Tabu'],
          'likes': 22000,
          'trailerViews': '13.5M',
          'featured': true,
        },
      ],
      'Thriller': [
        {
          '_id': 'thriller_1',
          'title': 'HIT: The 2nd Case',
          'genre': 'Thriller',
          'subGenre': ['All', 'Crime', 'Mystery', 'Psychological'],
          'rating': '8.9',
          'year': '2022',
          'image': 'https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
          'tags': 'Thriller • Crime • Mystery',
          'desc': 'KD, a laidback cop in Vizag, investigates a gruesome murder case.',
          'budget': '₹15Cr',
          'boxOffice': '₹45Cr',
          'cast': ['Adivi Sesh', 'Meenakshi Chaudhary'],
          'likes': 10400,
          'trailerViews': '5.8M',
          'featured': true,
        },
        {
          '_id': 'thriller_2',
          'title': 'Goodachari',
          'genre': 'Thriller',
          'subGenre': ['All', 'Spy', 'Crime', 'Mystery'],
          'rating': '9.0',
          'year': '2018',
          'image': 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
          'tags': 'Thriller • Spy • Blockbuster',
          'desc': 'A young intelligence agent gets framed for the murder of his bosses.',
          'budget': '₹6Cr',
          'boxOffice': '₹25Cr',
          'cast': ['Adivi Sesh', 'Sobhita Dhulipala', 'Prakash Raj'],
          'likes': 11800,
          'trailerViews': '6.1M',
          'featured': false,
        },
      ],
      'Horror': [
        {
          '_id': 'horror_1',
          'title': 'Virupaksha',
          'genre': 'Horror',
          'subGenre': ['All', 'Supernatural', 'Psychological'],
          'rating': '9.0',
          'year': '2023',
          'image': 'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4',
          'tags': 'Horror • Supernatural • Mystery',
          'desc': 'Mysterious deaths occur in a remote village due to an ancient occult curse.',
          'budget': '₹30Cr',
          'boxOffice': '₹100Cr',
          'cast': ['Sai Dharam Tej', 'Samyuktha Menon'],
          'likes': 13100,
          'trailerViews': '7.4M',
          'featured': true,
        },
        {
          '_id': 'horror_2',
          'title': 'Masooda',
          'genre': 'Horror',
          'subGenre': ['All', 'Supernatural', 'Gothic'],
          'rating': '8.7',
          'year': '2022',
          'image': 'https://images.unsplash.com/photo-1533929736458-ca588d08c8be?w=600',
          'videoUrl': 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4',
          'tags': 'Horror • Supernatural',
          'desc': 'A timid young man helps his single mother neighbor when her daughter gets possessed.',
          'budget': '₹3Cr',
          'boxOffice': '₹15Cr',
          'cast': ['Thiruveer', 'Sangeetha', 'Kavya Kalyanram'],
          'likes': 8200,
          'trailerViews': '4.3M',
          'featured': false,
        },
      ],
    };

    return fallbackMap[genre] ?? fallbackMap['Action']!;
  }

  List<Map<String, dynamic>> _sectionMovies(
      List<Map<String, dynamic>> all, int idx) {
    if (_cachedSorted.isEmpty) return [];
    final count = _sections.length;
    if (count == 0) return _cachedSorted;
    final perSection = (_cachedSorted.length / count).ceil();
    final start = idx * perSection;
    if (start >= _cachedSorted.length) return [];
    final end = (start + perSection).clamp(0, _cachedSorted.length);
    return _cachedSorted.sublist(start, end);
  }

  // ── Stats ─────────────────────────────────────────────────────────────────
  double _avgRating(List<Map<String, dynamic>> movies) {
    if (movies.isEmpty) return 0;
    return movies.fold(0.0, (s, m) =>
        s + (double.tryParse(m['rating']?.toString() ?? '0') ?? 0)) /
        movies.length;
  }

  String _topRatedTitle(List<Map<String, dynamic>> movies) {
    if (movies.isEmpty) return 'N/A';
    return movies.reduce((a, b) {
      final ra = double.tryParse(a['rating']?.toString() ?? '0') ?? 0;
      final rb = double.tryParse(b['rating']?.toString() ?? '0') ?? 0;
      return ra >= rb ? a : b;
    })['title'] ?? 'N/A';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0B12),
      body: buildScreenState(
        onRetry: _fetchGenreMovies,
        buildLoading: CustomScrollView(
          slivers: [
            _buildAppBar(),
            SliverFillRemaining(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 4,
                itemBuilder: (_, _) => const MovieCardSkeleton(),
              ),
            ),
          ],
        ),
        buildSuccess: () {
          final filtered = _filterMovies(_movies);
          _cachedSorted = List.from(filtered)
            ..sort((a, b) {
              final rA = double.tryParse(a['rating']?.toString() ?? '0') ?? 0;
              final rB = double.tryParse(b['rating']?.toString() ?? '0') ?? 0;
              return rB.compareTo(rA);
            });

          return CustomScrollView(
            slivers: [
              _buildAppBar(),
              // Chips
              SliverToBoxAdapter(child: _buildChips()),
              // Stats banner
              if (_cachedSorted.isNotEmpty)
                SliverToBoxAdapter(
                    child: _StatsBanner(
                  movies: _cachedSorted,
                  avg: _avgRating(_cachedSorted),
                  topTitle: _topRatedTitle(_cachedSorted),
                  accent: widget.genreColor,
                )),
              // Empty state
              if (filtered.isEmpty)
                SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.movie_filter_outlined,
                            size: 64,
                            color: widget.genreColor.withValues(alpha: 0.4)),
                        const SizedBox(height: 16),
                        Text('No movies for this filter',
                            style: GoogleFonts.outfit(
                                color: Colors.white54, fontSize: 16)),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () =>
                              setState(() => _selectedChipIndex = 0),
                          child: Text('Show All',
                              style: GoogleFonts.outfit(
                                  color: widget.genreColor,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                // Featured hero
                SliverToBoxAdapter(
                    child: _FeaturedHero(
                  movie: _cachedSorted.first,
                  accent: widget.genreColor,
                  genreName: widget.genreName,
                )),
                // Sections
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) {
                      if (i >= _sections.length) {
                        return const SizedBox(height: 60);
                      }
                      return _MovieSection(
                        title: _sections[i],
                        movies: _sectionMovies(filtered, i),
                        accent: widget.genreColor,
                        genreName: widget.genreName,
                      );
                    },
                    childCount: _sections.length + 1,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  // ── App Bar ───────────────────────────────────────────────────────────────
  Widget _buildAppBar() {
    final emoji = _genreEmoji[widget.genreName] ?? '🎬';
    return SliverAppBar(
      pinned: true,
      expandedHeight: 140,
      backgroundColor: const Color(0xFF0A0B12),
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.07),
            border: Border.all(
                color: widget.genreColor.withValues(alpha: 0.5))),
          child: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 15),
        ),
        onPressed: () {
          if (widget.onBackPressed != null) {
            widget.onBackPressed!();
          } else {
            Navigator.pop(context);
          }
        },
      ),
      actions: [
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.07),
              border: Border.all(color: widget.genreColor.withValues(alpha: 0.5)),
            ),
            child: CineCustomShareIcon(
              size: 15,
              color: Colors.white,
              style: CineShareIconStyle.iosBoxArrow,
            ),
          ),
          onPressed: () {
            CineShareSheet.show(
              context,
              sharedItem: {
                'itemType': 'genre_movie',
                'title': '${widget.genreName} Telugu Cinema Collection',
              },
            );
          },
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(fit: StackFit.expand, children: [
          // bg gradient
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  widget.genreColor.withValues(alpha: 0.25),
                  const Color(0xFF0A0B12),
                ],
              ),
            ),
          ),
          // subtle grid
          Positioned.fill(
            child: CustomPaint(
              painter: _GridPainter(
                  color: widget.genreColor.withValues(alpha: 0.25)),
            ),
          ),
          // Glowing emoji background orb
          Positioned(
            right: -20, top: 10,
            child: Text(emoji,
                style: TextStyle(
                    fontSize: 110,
                    shadows: [
                      Shadow(
                          color: widget.genreColor.withValues(alpha: 0.35),
                          blurRadius: 30)
                    ])),
          ),
          // Title
          Positioned(
            left: 20, bottom: 20,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ShaderMask(
                    shaderCallback: (b) => LinearGradient(
                      colors: [Colors.white, widget.genreColor],
                    ).createShader(b),
                    child: Text(widget.genreName.toUpperCase(),
                        style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1)),
                  ),
                  const SizedBox(height: 4),
                  Text('Telugu Cinema Collection',
                      style: GoogleFonts.outfit(
                          color: Colors.white38,
                          fontSize: 12,
                          letterSpacing: 0.5)),
                ]),
          ),
        ]),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.5),
        child: Container(
          height: 1.5,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                widget.genreColor,
                widget.genreColor.withValues(alpha: 0.1)
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Sub-genre chips ───────────────────────────────────────────────────────
  Widget _buildChips() {
    return SizedBox(
      height: 52,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        itemCount: _chips.length,
        itemBuilder: (_, i) {
          final selected = _selectedChipIndex == i;
          return GestureDetector(
            onTap: () => setState(() => _selectedChipIndex = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: selected
                    ? LinearGradient(colors: [
                        widget.genreColor,
                        widget.genreColor.withValues(alpha: 0.6),
                      ])
                    : null,
                color: selected
                    ? null
                    : Colors.white.withValues(alpha: 0.07),
                border: Border.all(
                  color: selected
                      ? widget.genreColor
                      : Colors.white.withValues(alpha: 0.15),
                  width: selected ? 0 : 1,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                            color:
                                widget.genreColor.withValues(alpha: 0.35),
                            blurRadius: 10,
                            spreadRadius: -2)
                      ]
                    : null,
              ),
              child: Text(
                _chips[i],
                style: GoogleFonts.outfit(
                  color: selected ? Colors.white : Colors.white54,
                  fontSize: 13,
                  fontWeight:
                      selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─── Stats Banner ─────────────────────────────────────────────────────────────
class _StatsBanner extends StatelessWidget {
  final List<Map<String, dynamic>> movies;
  final double avg;
  final String topTitle;
  final Color accent;

  const _StatsBanner({
    required this.movies,
    required this.avg,
    required this.topTitle,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.03),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(children: [
        _Stat('${movies.length}', 'MOVIES', accent),
        _divider(accent),
        _Stat(avg.toStringAsFixed(1), 'AVG RATING', Colors.amber),
        _divider(accent),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text('TOP RATED',
                    style: GoogleFonts.outfit(
                        color: Colors.white30,
                        fontSize: 9,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(topTitle,
                    style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800),
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis),
              ]),
        ),
      ]),
    );
  }

  Widget _divider(Color c) => Container(
      width: 1, height: 30,
      color: c.withValues(alpha: 0.2),
      margin: const EdgeInsets.symmetric(horizontal: 14));
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _Stat(this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: GoogleFonts.outfit(
                  color: color,
                  fontSize: 20,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(label,
              style: GoogleFonts.outfit(
                  color: Colors.white30,
                  fontSize: 9,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700)),
        ],
      );
}

// ─── Featured Hero Banner ─────────────────────────────────────────────────────
class _FeaturedHero extends StatelessWidget {
  final Map<String, dynamic> movie;
  final Color accent;
  final String genreName;
  const _FeaturedHero(
      {required this.movie, required this.accent, required this.genreName});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => MovieInfoScreen(movie: movie, isGenreMovie: true)),
      ),
      child: Container(
        height: 240,
        margin: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
                color: accent.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 8)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(fit: StackFit.expand, children: [
            CachedNetworkImage(
              imageUrl: movie['image'] ?? '',
              fit: BoxFit.cover,
              errorWidget: (_, _, _) =>
                  Container(color: const Color(0xFF13151A)),
            ),
            // Gradient overlay
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.5),
                    Colors.black.withValues(alpha: 0.95),
                  ],
                  stops: const [0.2, 0.55, 1.0],
                ),
              ),
            ),
            // Featured badge
            Positioned(
              top: 14, left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                      colors: [accent, accent.withValues(alpha: 0.7)]),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                        color: accent.withValues(alpha: 0.45), blurRadius: 10)
                  ],
                ),
                child: Text('⭐ FEATURED',
                    style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5)),
              ),
            ),
            // Rating
            Positioned(
              top: 14, right: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.6), width: 1.2),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.star_rounded,
                      color: Colors.amber, size: 13),
                  const SizedBox(width: 3),
                  Text(movie['rating'] ?? '',
                      style: GoogleFonts.outfit(
                          color: Colors.amber,
                          fontSize: 12,
                          fontWeight: FontWeight.w900)),
                ]),
              ),
            ),
            // Title block
            Positioned(
              bottom: 16, left: 16, right: 16,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(movie['title'] ?? '',
                        style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            shadows: [
                              Shadow(
                                  color: accent.withValues(alpha: 0.6),
                                  blurRadius: 12)
                            ])),
                    const SizedBox(height: 6),
                    Row(children: [
                      if (movie['year'] != null) ...[
                        _PillTag(movie['year'], Colors.white24),
                        const SizedBox(width: 6),
                      ],
                      _PillTag(genreName, accent.withValues(alpha: 0.7)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border:
                              Border.all(color: Colors.white24, width: 1),
                        ),
                        child: Text('View Details →',
                            style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ),
                    ]),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _PillTag extends StatelessWidget {
  final String text;
  final Color color;
  const _PillTag(this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(6)),
        child: Text(text,
            style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700)),
      );
}

// ─── Movie Section ────────────────────────────────────────────────────────────
class _MovieSection extends StatelessWidget {
  final String title;
  final List<Map<String, dynamic>> movies;
  final Color accent;
  final String genreName;

  const _MovieSection({
    required this.title,
    required this.movies,
    required this.accent,
    required this.genreName,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Section header
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
        child: Row(children: [
          Container(
            width: 4, height: 20,
            decoration: BoxDecoration(
              gradient:
                  LinearGradient(colors: [accent, accent.withValues(alpha: 0.4)]),
              borderRadius: BorderRadius.circular(2),
              boxShadow: [
                BoxShadow(
                    color: accent.withValues(alpha: 0.5), blurRadius: 6)
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title,
                style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    letterSpacing: 0.3)),
          ),
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => _SeeAllScreen(
                    title: title, movies: movies, accent: accent),
              ),
            ),
            child: Row(children: [
              Text('See all',
                  style: GoogleFonts.outfit(
                      color: accent, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(width: 3),
              Icon(Icons.arrow_forward_ios_rounded, color: accent, size: 11),
            ]),
          ),
        ]),
      ),
      // Horizontal scroll of movie cards
      SizedBox(
        height: 235,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          itemCount: movies.length,
          itemBuilder: (ctx, i) =>
              _MovieCard(movie: movies[i], accent: accent),
        ),
      ),
      const SizedBox(height: 4),
    ]);
  }
}

// ─── Movie Card ───────────────────────────────────────────────────────────────
class _MovieCard extends StatefulWidget {
  final Map<String, dynamic> movie;
  final Color accent;
  const _MovieCard({required this.movie, required this.accent});

  @override
  State<_MovieCard> createState() => _MovieCardState();
}

class _MovieCardState extends State<_MovieCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _glowCtrl;
  late Animation<double> _glow;

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _glow = CurvedAnimation(parent: _glowCtrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _glowCtrl.dispose();
    super.dispose();
  }

  void _onTap() {
    _glowCtrl.forward(from: 0);
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) {
        Navigator.push(
          context,
          PageRouteBuilder(
            pageBuilder: (_, _, _) =>
                MovieInfoScreen(movie: widget.movie, isGenreMovie: true),
            transitionsBuilder: (_, anim, _, child) => FadeTransition(
              opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
              child: ScaleTransition(
                scale: Tween(begin: 0.97, end: 1.0).animate(
                    CurvedAnimation(parent: anim, curve: Curves.easeOut)),
                child: child,
              ),
            ),
            transitionDuration: const Duration(milliseconds: 260),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;
    final rating = movie['rating']?.toString() ?? '';

    return GestureDetector(
      onTap: _onTap,
      child: AnimatedBuilder(
        animation: _glow,
        builder: (_, child) => Container(
          width: 138,
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Color.lerp(
                  Colors.white.withValues(alpha: 0.12),
                  widget.accent,
                  _glow.value)!,
              width: 1 + _glow.value,
            ),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 10,
                  offset: const Offset(0, 5)),
              if (_glow.value > 0.01)
                BoxShadow(
                    color: widget.accent.withValues(alpha: _glow.value * 0.5),
                    blurRadius: 18, spreadRadius: 1),
            ],
          ),
          child: child,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(fit: StackFit.expand, children: [
            // Poster
            CachedNetworkImage(
              imageUrl: movie['image'] ?? '',
              fit: BoxFit.cover,
              placeholder: (_, _) => Container(
                color: const Color(0xFF13151A),
                child: Center(
                  child: CircularProgressIndicator(
                      color: widget.accent, strokeWidth: 2),
                ),
              ),
              errorWidget: (_, _, _) => Container(
                  color: const Color(0xFF13151A),
                  child:
                      const Icon(Icons.broken_image, color: Colors.white24)),
            ),
            // Bottom gradient
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.9),
                  ],
                  stops: const [0.45, 1.0],
                ),
              ),
            ),
            // Title & year
            Positioned(
              bottom: 8, left: 8, right: 8,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(movie['title'] ?? '',
                        style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    if (movie['year'] != null) ...[
                      const SizedBox(height: 2),
                      Text(movie['year'],
                          style: GoogleFonts.outfit(
                              color: Colors.white54, fontSize: 10)),
                    ],
                  ]),
            ),
            // Rating badge (top right)
            if (rating.isNotEmpty)
              Positioned(
                top: 8, right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: Colors.amber.withValues(alpha: 0.65),
                        width: 1),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.star_rounded,
                        color: Colors.amber, size: 10),
                    const SizedBox(width: 2),
                    Text(rating,
                        style: GoogleFonts.outfit(
                            color: Colors.amber,
                            fontSize: 10,
                            fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
            // Genre tag (top left)
            Positioned(
              top: 8, left: 8,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: widget.accent.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text('TELUGU',
                    style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 7,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.3)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ─── See All Screen (Grid) ────────────────────────────────────────────────────
class _SeeAllScreen extends StatelessWidget {
  final String title;
  final List<Map<String, dynamic>> movies;
  final Color accent;

  const _SeeAllScreen(
      {required this.title, required this.movies, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0B12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0B12),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(title,
            style: GoogleFonts.outfit(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 16)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                Colors.transparent,
                accent.withValues(alpha: 0.5),
                Colors.transparent,
              ]),
            ),
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 0.55,
            crossAxisSpacing: 10,
            mainAxisSpacing: 14,
          ),
          itemCount: movies.length,
          itemBuilder: (ctx, i) {
            final m = movies[i];
            return GestureDetector(
              onTap: () => Navigator.push(
                ctx,
                MaterialPageRoute(
                    builder: (_) => MovieInfoScreen(movie: m)),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border:
                              Border.all(color: Colors.white12),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 8,
                                offset: const Offset(0, 4))
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CachedNetworkImage(
                                  imageUrl: m['image'] ?? '',
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) =>
                                      Container(color: const Color(0xFF13151A)),
                                ),
                                if (m['rating'] != null)
                                  Positioned(
                                    top: 6, right: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 5, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                            alpha: 0.7),
                                        borderRadius:
                                            BorderRadius.circular(6),
                                        border: Border.all(
                                            color: Colors.amber
                                                .withValues(alpha: 0.5)),
                                      ),
                                      child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.star_rounded,
                                                color: Colors.amber,
                                                size: 10),
                                            const SizedBox(width: 2),
                                            Text(m['rating'],
                                                style: GoogleFonts.outfit(
                                                    color: Colors.amber,
                                                    fontSize: 10,
                                                    fontWeight:
                                                        FontWeight.bold)),
                                          ]),
                                    ),
                                  ),
                              ]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(m['title'] ?? '',
                        style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    if (m['year'] != null)
                      Text(m['year'],
                          style: GoogleFonts.outfit(
                              color: Colors.white38, fontSize: 9)),
                  ]),
            );
          },
        ),
      ),
    );
  }
}

// ─── Shared painters ──────────────────────────────────────────────────────────
class _GridPainter extends CustomPainter {
  final Color color;
  const _GridPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.8;
    const step = 30.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}
