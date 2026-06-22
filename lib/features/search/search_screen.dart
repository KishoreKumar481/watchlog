import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme.dart';
import '../../core/shared_widgets.dart';
import '../../models/media_item.dart';
import '../../services/tmdb_service.dart';
import '../../services/omdb_service.dart';
import '../../services/imdb_cache_service.dart';
import '../../core/constants.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with SingleTickerProviderStateMixin {
  final TmdbService _tmdbService = TmdbService();
  final OmdbService _omdbService = OmdbService();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _debounce;

  String _activeFilter = 'all';
  List<MediaItem> _results = [];
  bool _isLoading = false;
  String? _error;
  Map<int, double> _imdbRatings = {};
  int _searchGen = 0;
  String _lastSearchedText = '';
  final Map<String, List<MediaItem>> _resultCache = {};

  final List<_FilterTab> _tabs = const [
    _FilterTab('All', 'all'),
    _FilterTab('Movies', 'movie'),
    _FilterTab('TV Series', 'tv'),
    _FilterTab('Anime', 'anime'),
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _focusNode.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged() {
    final text = _searchController.text;
    if (text.trim() == _lastSearchedText) return;
    _debounce?.cancel();
    _debounce = Timer(AppConstants.searchDebounce, () => _search(text));
  }

  Future<void> _search(String query, {bool skipLoading = false}) async {
    _lastSearchedText = query.trim();
    final gen = ++_searchGen; // increment and capture current value
    if (query.trim().isEmpty) {
      setState(() {
        _results = [];
        _isLoading = false;
        _error = null;
      });
      return;
    }
    final cacheKey = '${query.trim()}|$_activeFilter';
    final cached = _resultCache[cacheKey];
    if (cached != null) {
      if (!mounted || gen != _searchGen) return;
      setState(() {
        _results = cached;
        _isLoading = false;
      });
      _fetchImdbRatings(gen);
      return;
    }
    if (!skipLoading) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final results = await _tmdbService.search(
        query: query.trim(),
        type: _activeFilter,
      );
      _resultCache[cacheKey] = results;
      if (!mounted || gen != _searchGen) return; // stale check
      setState(() {
        _results = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || gen != _searchGen) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
    _fetchImdbRatings(gen);
  }

  void _onFilterChanged(String filter) {
    setState(() {
      _activeFilter = filter;
    });
    if (_searchController.text.trim().isNotEmpty) {
      _search(_searchController.text, skipLoading: true);
    }
  }

  Future<void> _fetchImdbRatings(int gen) async {
    if (_results.isEmpty) return;
    await ImdbCacheService.batchFetchImdbRatings(
      items: _results,
      omdbService: _omdbService,
      onUpdate: (ratings) {
        if (gen != _searchGen) return; // new search started? discard
        _imdbRatings = ratings;
        if (mounted) setState(() {});
      },
      isCancelled: () async => gen != _searchGen,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            // search box
            child: TextField(
              controller: _searchController,
              focusNode: _focusNode,
              decoration: InputDecoration(
                hintText: 'Search movies, series, anime...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _resultCache.clear();
                          _lastSearchedText = '';
                          _searchController.clear();
                          _focusNode.unfocus();
                        },
                      )
                    : null,
              ),
              inputFormatters: [LengthLimitingTextInputFormatter(100)],
            ),
          ),
          // filter boxes
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _tabs.map((tab) {
                final isSelected = _activeFilter == tab.value;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    label: Text(tab.label),
                    selected: isSelected,
                    onSelected: (_) => _onFilterChanged(tab.value),
                    backgroundColor: AppTheme.darkGrey,
                    selectedColor: AppTheme.accentRed,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppTheme.textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                );
              }).toList(), // here children parameter of ListView require a list
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: _buildResults()),
        ],
      ),
    );
  }

  Widget _buildResults() {
    if (_searchController.text.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search,
              color: Colors.grey.withValues(alpha: 0.3),
              size: 80,
            ),
            const SizedBox(height: 16),
            const Text(
              'Search for movies, TV series, or anime',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }
    if (_isLoading) return const SearchShimmer();
    if (_error != null) return ErrorWidgetCustom(message: _error!);
    if (_results.isEmpty) {
      return const Center(
        child: Text('No results found', style: TextStyle(color: Colors.grey)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final item = _results[index];
        return _buildSearchResultItem(item);
      },
    );
  }

  Widget _buildSearchResultItem(MediaItem item) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _focusNode.unfocus();
          final type = item.mediaType == 'anime' || item.type == 'tv'
              ? 'tv'
              : 'movie';
          Navigator.pushNamed(
            context,
            '/detail',
            arguments: {
              'id': item.id,
              'type': type,
              'title': item.displayTitle,
            },
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              MediaPoster(posterPath: item.posterPath, width: 70, height: 105),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (item.year.isNotEmpty)
                          Text(
                            item.year,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 13,
                            ),
                          ),
                        if (item.year.isNotEmpty) const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.darkGrey,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.mediaType?.toUpperCase() ??
                                item.type.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    RatingBadge(
                      rating: _imdbRatings[item.id] ?? item.voteAverage,
                      size: 14,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterTab {
  final String label;
  final String value;
  const _FilterTab(this.label, this.value);
}
