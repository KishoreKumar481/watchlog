import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme.dart';
import '../../core/shared_widgets.dart';
import '../../models/media_item.dart';
import '../../services/tmdb_service.dart';
import '../../services/omdb_service.dart';
import '../../services/imdb_cache_service.dart';
import '../../core/constants.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TmdbService _tmdbService = TmdbService();
  final OmdbService _omdbService = OmdbService();
  final List<MediaItem> _trending = [];
  final List<MediaItem> _popularMovies = [];
  final List<MediaItem> _popularTv = [];
  final Map<int, double> _imdbRatings = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _tmdbService.getTrending(type: 'all', page: 1),
        _tmdbService.getPopular(type: 'movie', page: 1),
        _tmdbService.getPopular(type: 'tv', page: 1),
      ]);
      if (!mounted) return;
      setState(() {
        _trending
          ..clear()
          ..addAll(results[0]);
        _popularMovies
          ..clear()
          ..addAll(results[1]);
        _popularTv
          ..clear()
          ..addAll(results[2]);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
    _fetchImdbRatings();
  }

  Future<void> _fetchImdbRatings() async {
    final allItems = [..._trending, ..._popularMovies, ..._popularTv];
    if (allItems.isEmpty) return;

    final missingIds = ImdbCacheService.instance.filterMissing(
      allItems.map((e) => e.id).toSet(),
    );

    for (final item in allItems) {
      final cached = ImdbCacheService.instance.get(item.id);
      if (cached != null) _imdbRatings[item.id] = cached;
    }
    if (missingIds.isEmpty) {
      if (mounted) setState(() {});
      return;
    }

    final missingItems = allItems
        .where((e) => missingIds.contains(e.id))
        .toList();

    for (var i = 0; i < missingItems.length; i += 5) {
      final batch = missingItems.skip(i).take(5).toList();
      await Future.wait(
        batch.map((item) async {
          final rating = await _omdbService.searchByTitle(
            item.displayTitle,
            item.year,
          );
          if (rating != null) {
            await ImdbCacheService.instance.put(item.id, rating);
            _imdbRatings[item.id] = rating;
          }
        }),
      );
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WatchLog')),
      body: _isLoading
          ? const LoadingShimmer() // the skeleton when loading
          : _error != null
          ? ErrorWidgetCustom(message: _error!, onRetry: _loadData)
          : RefreshIndicator(
              onRefresh: _loadData, // function to call when user pulls down
              child: SingleChildScrollView(
                physics:
                    const AlwaysScrollableScrollPhysics(), // allows user to scroll even there is nothing. useful for pull to refresh
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeroBanner(),
                    const SizedBox(height: 8),
                    _buildSection('Trending This Week', _trending),
                    _buildSection('Popular Movies', _popularMovies),
                    _buildSection('Popular TV Series', _popularTv),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildHeroBanner() {
    if (_trending.isEmpty) return const SizedBox.shrink();
    final items = _trending.take(5).toList();
    return SizedBox(
      height: 240,
      child: PageView.builder(
        // pageView is used to banner with slideshow
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return GestureDetector(
            onTap: () => _navigateToDetail(item),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CachedNetworkImage(
                  imageUrl:
                      '${AppConstants.backdropSizeW1280}${item.backdropPath ?? item.posterPath ?? ''}',
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) =>
                      Container(color: AppTheme.darkCard),
                ),
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.displayTitle,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            item.year,
                            style: const TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(width: 12),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_imdbRatings.containsKey(item.id))
                                RatingBadge(
                                  rating:
                                      _imdbRatings[item.id] ?? item.voteAverage,
                                  size: 14,
                                  color: _imdbRatings.containsKey(item.id)
                                      ? AppTheme.imdbYellow
                                      : null,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSection(String title, List<MediaItem> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MediaPoster(
                      posterPath: item.posterPath,
                      width: 120,
                      height: 155,
                      onTap: () => _navigateToDetail(item),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 120,
                      child: Text(
                        item.displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    Row(
                      children: [
                        if (_imdbRatings.containsKey(item.id) ||
                            item.voteAverage > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_imdbRatings.containsKey(item.id))
                                const Text(
                                  'IMDB ',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: Colors.grey,
                                  ),
                                ),
                              const Icon(
                                Icons.star,
                                color: AppTheme.imdbYellow,
                                size: 12,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                (_imdbRatings[item.id] ?? item.voteAverage)
                                    .toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _navigateToDetail(MediaItem item) {
    final type = item.type == 'tv' || item.mediaType == 'anime'
        ? 'tv'
        : 'movie';
    Navigator.pushNamed(
      context,
      '/detail',
      arguments: {'id': item.id, 'type': type, 'title': item.displayTitle},
    );
  }
}
