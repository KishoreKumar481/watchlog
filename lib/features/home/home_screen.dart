import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme.dart';
import '../../core/shared_widgets.dart';
import '../../models/media_item.dart';
import '../../providers/tmdb_providers.dart';
import '../../services/imdb_cache_service.dart';
import '../../services/omdb_service.dart';
import '../../core/constants.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final Map<int, double> _imdbRatings = {};
  bool _imdbFetched = false;

  Future<void> _fetchImdbRatings() async {
    final trending = ref.read(trendingProvider).valueOrNull ?? [];
    final movies = ref.read(popularMoviesProvider).valueOrNull ?? [];
    final tv = ref.read(popularTvProvider).valueOrNull ?? [];
    final allItems = [...trending, ...movies, ...tv];
    if (allItems.isEmpty) return;
    await ImdbCacheService.batchFetchImdbRatings(
      items: allItems,
      omdbService: OmdbService(),
      onUpdate: (ratings) {
        _imdbRatings
          ..clear()
          ..addAll(ratings);
        if (mounted) setState(() {});
      },
    );
  }

  void _triggerImdbFetch() {
    if (_imdbFetched) return;
    _imdbFetched = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchImdbRatings());
  }

  @override
  Widget build(BuildContext context) {
    final trendingAsync = ref.watch(trendingProvider);
    final popularMoviesAsync = ref.watch(popularMoviesProvider);
    final popularTvAsync = ref.watch(popularTvProvider);

    if (trendingAsync.isLoading &&
        popularMoviesAsync.isLoading &&
        popularTvAsync.isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('WatchLog')),
        body: const HomeShimmer(),
      );
    }

    final errorObj = trendingAsync.hasError
        ? trendingAsync.error
        : popularMoviesAsync.hasError
            ? popularMoviesAsync.error
            : popularTvAsync.hasError
                ? popularTvAsync.error
                : null;
    if (errorObj != null &&
        !trendingAsync.hasValue &&
        !popularMoviesAsync.hasValue &&
        !popularTvAsync.hasValue) {
      return Scaffold(
        appBar: AppBar(title: const Text('WatchLog')),
        body: ErrorWidgetCustom(
          message: errorObj.toString(),
          onRetry: () {
            ref.invalidate(trendingProvider);
            ref.invalidate(popularMoviesProvider);
            ref.invalidate(popularTvProvider);
          },
        ),
      );
    }

    final trending = trendingAsync.valueOrNull ?? [];
    final popularMovies = popularMoviesAsync.valueOrNull ?? [];
    final popularTv = popularTvAsync.valueOrNull ?? [];

    _triggerImdbFetch();

    return Scaffold(
      appBar: AppBar(title: const Text('WatchLog')),
      body: RefreshIndicator(
        onRefresh: () async {
          _imdbFetched = false;
          ref.invalidate(trendingProvider);
          ref.invalidate(popularMoviesProvider);
          ref.invalidate(popularTvProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeroBanner(trending),
              const SizedBox(height: 8),
              _buildSection('Trending This Week', trending),
              _buildSection('Popular Movies', popularMovies),
              _buildSection('Popular TV Series', popularTv),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroBanner(List<MediaItem> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    final displayItems = items.take(5).toList();
    return SizedBox(
      height: 240,
      child: PageView.builder(
        itemCount: displayItems.length,
        itemBuilder: (context, index) {
          final item = displayItems[index];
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
                          if (_imdbRatings.containsKey(item.id))
                            RatingBadge(
                              rating: _imdbRatings[item.id] ?? item.voteAverage,
                              size: 14,
                              color: AppTheme.imdbYellow,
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
