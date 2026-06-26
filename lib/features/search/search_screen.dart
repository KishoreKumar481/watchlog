import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../core/shared_widgets.dart';
import '../../models/media_item.dart';
import '../../providers/tmdb_providers.dart';
import '../../services/imdb_cache_service.dart';
import '../../services/omdb_service.dart';
import '../../core/constants.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _debounce;

  String _activeFilter = 'all';
  String _query = '';
  Map<int, double> _imdbRatings = {};
  int _imdbGen = 0;
  bool _imdbFetched = false;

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
    _debounce?.cancel();
    _debounce = Timer(AppConstants.searchDebounce, () {
      final text = _searchController.text.trim();
      if (text == _query) return;
      setState(() {
        _query = text;
        _imdbFetched = false;
      });
    });
  }

  void _onFilterChanged(String filter) {
    setState(() {
      _activeFilter = filter;
      _imdbFetched = false;
    });
  }

  Future<void> _fetchImdbRatings() async {
    final gen = ++_imdbGen;
    final params = SearchParams(_query, _activeFilter);
    final results = ref.read(searchResultsProvider(params)).valueOrNull ?? [];
    if (results.isEmpty) return;
    await ImdbCacheService.batchFetchImdbRatings(
      items: results,
      omdbService: OmdbService(),
      onUpdate: (ratings) {
        if (gen != _imdbGen) return;
        _imdbRatings = ratings;
        if (mounted) setState(() {});
      },
      isCancelled: () async => gen != _imdbGen,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSearching = _query.isNotEmpty;
    final searchAsync = isSearching
        ? ref.watch(searchResultsProvider(SearchParams(_query, _activeFilter)))
        : null;

    if (searchAsync != null && searchAsync.hasValue && searchAsync.value!.isNotEmpty && !_imdbFetched) {
      _imdbFetched = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _fetchImdbRatings());
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                          _searchController.clear();
                          _query = '';
                          _focusNode.unfocus();
                          setState(() {});
                        },
                      )
                    : null,
              ),
              inputFormatters: [LengthLimitingTextInputFormatter(100)],
            ),
          ),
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
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: _buildResults(searchAsync)),
        ],
      ),
    );
  }

  Widget _buildResults(AsyncValue<List<MediaItem>>? searchAsync) {
    if (_searchController.text.isEmpty && _query.isEmpty) {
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

    if (searchAsync == null || searchAsync.isLoading) {
      return const SearchShimmer();
    }

    return searchAsync.when(
      loading: () => const SearchShimmer(),
      error: (e, _) => ErrorWidgetCustom(message: e.toString()),
      data: (results) {
        if (results.isEmpty) {
          return const Center(
            child: Text(
              'No results found',
              style: TextStyle(color: Colors.grey),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: results.length,
          itemBuilder: (context, index) => _buildSearchResultItem(results[index]),
        );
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
