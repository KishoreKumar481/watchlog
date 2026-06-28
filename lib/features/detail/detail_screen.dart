import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme.dart';
import '../../core/shared_widgets.dart';
import '../../models/media_item.dart';
import '../../models/season_detail.dart';
import '../../models/watch_entry.dart';
import '../../models/cast_crew.dart';
import '../../providers/watchlist_providers.dart';
import '../../providers/tmdb_providers.dart';
import '../../providers/imdb_providers.dart';
import '../../providers/nav_providers.dart';
import '../../core/constants.dart';

class DetailScreen extends ConsumerStatefulWidget {
  final int id;
  final String type;
  final String title;

  const DetailScreen({
    super.key,
    required this.id,
    required this.type,
    required this.title,
  });

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  MediaDetail? _detail;
  Credits? _credits;
  List<EpisodeDetail> _episodes = [];
  double? _imdbRating;
  int _selectedSeason = 1;
  int _totalSeasons = 0;
  bool _isLoading = true;
  bool _isLoadingEpisodes = false;
  String? _error;
  WatchEntry? _watchEntry;
  bool _isInWatchlist = false;
  bool _isWatched = false;
  bool _isDroppedReAdd = false;
  Timer? _snackBarTimer;
  final ScrollController _scrollController = ScrollController();
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>?
  _snackBarController;
  bool _showAppbar = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    final cachedDetail = ref
        .read(detailProvider(DetailParams(widget.id, widget.type)))
        .valueOrNull;
    if (cachedDetail != null) {
      _detail = cachedDetail;
      _credits = ref
          .read(creditsProvider(DetailParams(widget.id, widget.type)))
          .valueOrNull;
      _isLoading = false;
      _totalSeasons = cachedDetail.numberOfSeasons ?? 0;
      final existing = ref
          .read(watchlistProvider.notifier)
          .getByTmdbId(widget.id.toString());
      if (existing != null) {
        _watchEntry = existing;
        _isInWatchlist =
            existing.status != 'completed' && existing.status != 'dropped';
        _isWatched = existing.status == 'completed';
      }
      if (cachedDetail.isSeries) {
        final seasonNum = existing?.currentSeason ?? 1;
        final cachedSeason = ref
            .read(seasonEpisodesProvider(SeasonParams(widget.id, seasonNum)))
            .valueOrNull;
        if (cachedSeason != null) {
          _selectedSeason = seasonNum;
          _episodes = cachedSeason.episodes;
        }
      }
    }
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    if (_detail == null) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final detail = await ref.read(
        detailProvider(DetailParams(widget.id, widget.type)).future,
      );
      final credits = await ref.read(
        creditsProvider(DetailParams(widget.id, widget.type)).future,
      );

      WatchEntry? existingEntry;
      try {
        existingEntry = ref
            .read(watchlistProvider.notifier)
            .getByTmdbId(widget.id.toString());
      } catch (_) {}

      double? imdbRating;
      if (detail.imdbId != null && detail.imdbId!.isNotEmpty) {
        imdbRating = await ref
            .read(omdbServiceProvider)
            .getImdbRating(detail.imdbId!);
      }

      List<EpisodeDetail> episodes = [];
      final totalSeasons = detail.numberOfSeasons ?? 0;
      if (detail.isSeries && totalSeasons > 0) {
        try {
          final season = await ref.read(
            seasonEpisodesProvider(SeasonParams(widget.id, 1)).future,
          );
          episodes = season.episodes;
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _detail = detail;
        _credits = credits;
        _imdbRating = imdbRating;
        _episodes = episodes;
        _totalSeasons = totalSeasons;
        _isLoading = false;
        _watchEntry = existingEntry;
        _isInWatchlist =
            existingEntry != null &&
            existingEntry.status != 'completed' &&
            existingEntry.status != 'dropped';
        _isWatched = existingEntry?.status == 'completed';
        if (existingEntry != null && existingEntry.currentSeason > 0) {
          _selectedSeason = existingEntry.currentSeason;
          _loadSeasonEpisodes(existingEntry.currentSeason);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _loadSeasonEpisodes(int seasonNumber) async {
    final cachedSeason = ref
        .read(seasonEpisodesProvider(SeasonParams(widget.id, seasonNumber)))
        .valueOrNull;
    if (cachedSeason == null) {
      setState(() => _isLoadingEpisodes = true);
    }
    try {
      final season = await ref.read(
        seasonEpisodesProvider(SeasonParams(widget.id, seasonNumber)).future,
      );
      if (!mounted) return;
      setState(() {
        _episodes = season.episodes;
        _selectedSeason = seasonNumber;
        _isLoadingEpisodes = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingEpisodes = false);
    }
  }

  void _toggleWatchlist() async {
    if (_detail == null) return;
    if (_watchEntry != null && _watchEntry!.status == 'dropped') {
      _watchEntry!.status = widget.type == 'tv' ? 'watching' : 'plan_to_watch';
      await _watchEntry!.save();
      setState(() {
        _isInWatchlist = true;
        _isDroppedReAdd = widget.type == 'tv';
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              widget.type == 'tv' ? 'Moved to Watching' : 'Added to watchlist',
            ),
          ),
        );
      return;
    }
    if (_isDroppedReAdd &&
        _watchEntry != null &&
        _watchEntry!.status == 'watching') {
      _watchEntry!.status = 'dropped';
      await _watchEntry!.save();
      setState(() {
        _isInWatchlist = false;
        _isDroppedReAdd = false;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Moved to Dropped')));
      return;
    }
    if (_isInWatchlist && _watchEntry != null) {
      final saved = _watchEntry!;
      await ref.read(watchlistProvider.notifier).delete(_watchEntry!);
      setState(() {
        _isInWatchlist = false;
        _isWatched = false;
        _watchEntry = null;
      });
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      _snackBarController = messenger.showSnackBar(SnackBar(
        content: Text('Removed from ${AppConstants.statusLabel(saved.status)}'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: AppTheme.accentRed,
          onPressed: () {
            _snackBarTimer?.cancel();
            _snackBarController?.close();
            ref.read(watchlistProvider.notifier).addOrUpdate(saved);
            setState(() {
              _isInWatchlist = saved.status != 'completed' && saved.status != 'dropped';
              _isWatched = saved.status == 'completed';
              _watchEntry = saved;
            });
          },
        ),
      ));
      _snackBarTimer = Timer(const Duration(seconds: 4), () {
        _snackBarController?.close();
      });
    } else {
      final entry = WatchEntry(
        tmdbId: widget.id.toString(),
        type: widget.type,
        title: _detail!.displayTitle,
        posterPath: _detail!.posterPath,
        imdbId: _detail!.imdbId,
        imdbRating: _imdbRating ?? 0,
        status: 'plan_to_watch',
      );
      await ref.read(watchlistProvider.notifier).addOrUpdate(entry);
      setState(() {
        _isInWatchlist = true;
        _watchEntry = entry;
      });
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      _snackBarController = messenger.showSnackBar(
        SnackBar(
          content: const Text('Added to watchlist'),
          action: SnackBarAction(
            label: 'Show',
            textColor: AppTheme.accentRed,
            onPressed: () {
              _snackBarTimer?.cancel();
              _snackBarController?.close();
              ref.read(trackerTabIndexProvider.notifier).state = 0;
              ref.read(bottomNavIndexProvider.notifier).state = 2;
              Navigator.pop(context);
            },
          ),
        ),
      );
      _snackBarTimer = Timer(const Duration(seconds: 4), () {
        _snackBarController?.close();
      });
    }
  }

  void _toggleWatched() async {
    if (_detail == null) return;
    final entry =
        _watchEntry ??
        WatchEntry(
          tmdbId: widget.id.toString(),
          type: widget.type,
          title: _detail!.displayTitle,
          posterPath: _detail!.posterPath,
          imdbId: _detail!.imdbId,
          imdbRating: _imdbRating ?? 0,
        );
    if (_isWatched) {
      final saved = entry;
      await ref.read(watchlistProvider.notifier).delete(entry);
      setState(() {
        _isInWatchlist = false;
        _isWatched = false;
        _watchEntry = null;
      });
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      _snackBarController = messenger.showSnackBar(SnackBar(
        content: Text('Removed from ${AppConstants.statusLabel(saved.status)}'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: AppTheme.accentRed,
          onPressed: () {
            _snackBarTimer?.cancel();
            _snackBarController?.close();
            ref.read(watchlistProvider.notifier).addOrUpdate(saved);
            setState(() {
              _isInWatchlist = false;
              _isWatched = true;
              _watchEntry = saved;
            });
          },
        ),
      ));
      _snackBarTimer = Timer(const Duration(seconds: 4), () {
        _snackBarController?.close();
      });
    } else {
      entry.status = 'completed';
      entry.completedDate = DateTime.now();

      if (_detail!.isSeries && _detail!.seasons.isNotEmpty) {
        final allEpisodes = <String, bool>{};
        for (final season in _detail!.seasons) {
          if (season.seasonNumber == 0) continue;
          for (int e = 1; e <= season.episodeCount; e++) {
            allEpisodes['S${season.seasonNumber}E$e'] = true;
          }
        }
        entry.episodeWatchedMap = allEpisodes;
      }

      await ref.read(watchlistProvider.notifier).addOrUpdate(entry);
      setState(() {
        _isInWatchlist = false;
        _isWatched = true;
        _watchEntry = entry;
      });
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      _snackBarController = messenger.showSnackBar(
        SnackBar(
          content: const Text('Marked as watched!'),
          action: SnackBarAction(
            label: 'Show',
            textColor: AppTheme.accentRed,
            onPressed: () {
              _snackBarTimer?.cancel();
              _snackBarController?.close();
              ref.read(trackerTabIndexProvider.notifier).state = 2;
              ref.read(bottomNavIndexProvider.notifier).state = 2;
              Navigator.pop(context);
            },
          ),
        ),
      );
      _snackBarTimer = Timer(const Duration(seconds: 4), () {
        _snackBarController?.close();
      });
    }
  }

  void _toggleEpisode(int episodeNumber) async {
    bool _episodeMovedToWatching = false;
    WatchEntry? _episodeRemovedEntry;
    if (_watchEntry == null) {
      if (_detail == null) return;
      final entry = WatchEntry(
        tmdbId: widget.id.toString(),
        type: widget.type,
        title: _detail!.displayTitle,
        posterPath: _detail!.posterPath,
        imdbId: _detail!.imdbId,
        imdbRating: _imdbRating ?? 0,
        status: 'watching',
        currentSeason: _selectedSeason,
        currentEpisode: episodeNumber,
      );
      _episodeMovedToWatching = true;
      await ref.read(watchlistProvider.notifier).addOrUpdate(entry);
      setState(() {
        _watchEntry = entry;
        _isInWatchlist = false;
      });
    }
    final entry =
        ref
            .read(watchlistProvider.notifier)
            .getByTmdbId(widget.id.toString()) ??
        _watchEntry;
    if (entry == null) return;
    final key = 'S${_selectedSeason}E$episodeNumber';
    final currentlyWatched = entry.episodeWatchedMap[key] ?? false;
    await ref
        .read(watchlistProvider.notifier)
        .markEpisodeWatched(
          widget.id.toString(),
          _selectedSeason,
          episodeNumber,
          !currentlyWatched,
        );
    final updated = ref
        .read(watchlistProvider.notifier)
        .getByTmdbId(widget.id.toString());
    if (!mounted) return;

    bool newWatchedState = _isWatched;

    if (updated != null && _detail!.isSeries) {
      final totalEpisodes = _detail!.numberOfEpisodes ?? 0;
      if (currentlyWatched && updated.watchedEpisodeCount == 0) {
        final savedEntry = updated;
        _episodeRemovedEntry = savedEntry;
        await ref
            .read(watchlistProvider.notifier)
            .deleteByTmdbId(widget.id.toString());
        newWatchedState = false;
      } else if (!currentlyWatched && updated.status == 'plan_to_watch') {
        updated.status = 'watching';
        await updated.save();
        _episodeMovedToWatching = true;
      } else if (currentlyWatched && updated.status == 'completed') {
        updated.status = 'watching';
        await updated.save();
        _episodeMovedToWatching = true;
        newWatchedState = false;
      } else if (!currentlyWatched &&
          updated.status != 'completed' &&
          totalEpisodes > 0) {
        if (updated.watchedEpisodeCount >= totalEpisodes) {
          updated.status = 'completed';
          updated.completedDate = DateTime.now();
          await updated.save();
          newWatchedState = true;
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _watchEntry = ref
          .read(watchlistProvider.notifier)
          .getByTmdbId(widget.id.toString());
      _isWatched = newWatchedState;
      _isInWatchlist = false;
    });
    if (!mounted) return;
    if (_episodeMovedToWatching) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      _snackBarController = messenger.showSnackBar(SnackBar(
        content: const Text('Added to watching'),
        action: SnackBarAction(
          label: 'Show',
          textColor: AppTheme.accentRed,
          onPressed: () {
            _snackBarTimer?.cancel();
            _snackBarController?.close();
            ref.read(trackerTabIndexProvider.notifier).state = 1;
            ref.read(bottomNavIndexProvider.notifier).state = 2;
            Navigator.pop(context);
          },
        ),
      ));
      _snackBarTimer = Timer(const Duration(seconds: 4), () {
        _snackBarController?.close();
      });
    }
    if (newWatchedState) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      _snackBarController = messenger.showSnackBar(SnackBar(
        content: const Text('Marked as watched!'),
        action: SnackBarAction(
          label: 'Show',
          textColor: AppTheme.accentRed,
          onPressed: () {
            _snackBarTimer?.cancel();
            _snackBarController?.close();
            ref.read(trackerTabIndexProvider.notifier).state = 2;
            ref.read(bottomNavIndexProvider.notifier).state = 2;
            Navigator.pop(context);
          },
        ),
      ));
      _snackBarTimer = Timer(const Duration(seconds: 4), () {
        _snackBarController?.close();
      });
    }
    if (_episodeRemovedEntry != null) {
      final saved = _episodeRemovedEntry;
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      _snackBarController = messenger.showSnackBar(SnackBar(
        content: Text('Removed from ${AppConstants.statusLabel(saved.status)}'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: AppTheme.accentRed,
          onPressed: () {
            ref.read(watchlistProvider.notifier).addOrUpdate(saved);
            setState(() {
              _watchEntry = ref.read(watchlistProvider.notifier).getByTmdbId(widget.id.toString());
              _isInWatchlist = false;
            });
          },
        ),
      ));
      _snackBarTimer = Timer(const Duration(seconds: 4), () {
        _snackBarController?.close();
      });
    }
  }

  bool _isEpisodeWatched(int episodeNumber) {
    if (_watchEntry == null) return false;
    final key = 'S${_selectedSeason}E$episodeNumber';
    return _watchEntry!.episodeWatchedMap[key] ?? false;
  }

  Widget _buildLoadingOrError() {
    return Stack(
      children: [
        _isLoading
            ? const DetailShimmer()
            : ErrorWidgetCustom(message: _error!, onRetry: _loadDetail),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
      ],
    );
  }

  void _onScroll() {
    final show = _scrollController.offset > 120;
    if (show != _showAppbar) {
      setState(() => _showAppbar = show);
    }
  }

  @override
  void dispose() {
    _snackBarTimer?.cancel();
    _snackBarController?.close();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading || _error != null
          ? _buildLoadingOrError()
          : _buildContent(),
    );
  }

  Widget _buildContent() {
    if (_detail == null) return const SizedBox.shrink();
    return Stack(
      children: [
        CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildActionButtons(),
                  _buildInfoSection(),
                  _buildOverview(),
                  _buildCast(),
                  if (_detail!.isSeries) _buildSeasonSelector(),
                  if (_detail!.isSeries) _buildEpisodeTracker(),
                  if (_detail!.isSeries && _episodes.length > 1)
                    _buildSeasonChart(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            ignoring: !_showAppbar,
            child: AnimatedOpacity(
              opacity: _showAppbar ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: Container(
                color: Colors.black,
                child: SafeArea(
                  bottom: false,
                  child: SizedBox(
                    height: kToolbarHeight,
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: Text(
                            _detail!.displayTitle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    final screenHeight = MediaQuery.of(context).size.height;
    final headerHeight = (screenHeight * 0.32).clamp(220.0, 280.0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 1. Backdrop
        SizedBox(
          height: headerHeight,
          width: double.infinity,
          child: _detail!.backdropPath != null
              ? CachedNetworkImage(
                  imageUrl:
                      '${AppConstants.backdropSizeW1280}${_detail!.backdropPath}',
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: AppTheme.darkCard),
                  errorWidget: (_, __, ___) =>
                      Container(color: AppTheme.darkCard),
                )
              : Container(color: AppTheme.darkCard),
        ),

        // 2. Gradient
        Positioned(
          height: headerHeight,
          left: 0,
          right: 0,
          top: 0,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black87,
                  Colors.black,
                ],
                stops: [0.0, 0.4, 0.8, 1.0],
              ),
            ),
          ),
        ),

        // 3. Back button
        Positioned(
          top: 0,
          left: 0,
          child: SafeArea(
            child: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),

        // 4. Poster + title
        Positioned(
          bottom: 16,
          left: 16,
          right: 16,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl:
                      '${AppConstants.posterSizeW342}${_detail!.posterPath}',
                  width: 90,
                  height: 135,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(
                    width: 90,
                    height: 135,
                    color: AppTheme.darkCard,
                  ),
                  errorWidget: (_, __, ___) => Container(
                    width: 90,
                    height: 135,
                    color: AppTheme.darkCard,
                    child: const Icon(Icons.movie),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _detail!.displayTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (_detail!.tagline != null &&
                        _detail!.tagline!.isNotEmpty)
                      Text(
                        _detail!.tagline!,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (_detail!.year.isNotEmpty)
                          Text(
                            _detail!.year,
                            style: const TextStyle(color: Colors.white),
                          ),
                        if (_detail!.year.isNotEmpty) const SizedBox(width: 12),
                        RatingBadge(
                          rating: _imdbRating ?? _detail!.voteAverage,
                          size: 13,
                          color: AppTheme.imdbYellow,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              icon: Icon(
                _isDroppedReAdd ||
                        (_isInWatchlist &&
                            (_watchEntry == null ||
                                _watchEntry!.watchedEpisodeCount == 0))
                    ? Icons.check
                    : Icons.add,
              ),
              label: Text(
                _isDroppedReAdd
                    ? 'In Watching'
                    : _isInWatchlist &&
                          (_watchEntry == null ||
                              _watchEntry!.watchedEpisodeCount == 0)
                    ? 'In Watchlist'
                    : _watchEntry?.status == 'dropped' && widget.type == 'tv'
                    ? 'Add to Watching'
                    : 'Add to Watchlist',
              ),
              onPressed:
                  (_isWatched ||
                      (_watchEntry != null &&
                          _watchEntry!.watchedEpisodeCount > 0 &&
                          _watchEntry!.status != 'dropped' &&
                          !_isDroppedReAdd))
                  ? null
                  : _toggleWatchlist,
              style: ElevatedButton.styleFrom(
                backgroundColor: _isInWatchlist || _isWatched
                    ? AppTheme.darkGrey
                    : AppTheme.accentRed,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              icon: Icon(
                _isWatched ? Icons.check_circle : Icons.check_circle_outline,
              ),
              label: Text(_isWatched ? 'Watched' : 'Mark Watched'),
              onPressed: _toggleWatched,
              style: ElevatedButton.styleFrom(
                backgroundColor: _isWatched
                    ? AppTheme.darkGrey
                    : AppTheme.accentRed,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoBadge(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.darkGrey,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.accentRed),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildInfoSection() {
    if (_detail == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (_detail!.runtime != null && _detail!.runtime! > 0)
                _infoBadge(Icons.timer_outlined, '${_detail!.runtime} min'),
              if (_detail!.numberOfSeasons != null)
                _infoBadge(
                  Icons.tv,
                  '${_detail!.numberOfSeasons} ${_detail!.numberOfSeasons == 1 ? 'Season' : 'Seasons'} ',
                ),
              if (_detail!.numberOfEpisodes != null)
                _infoBadge(
                  Icons.videocam_outlined,
                  '${_detail!.numberOfEpisodes} ${_detail!.numberOfEpisodes == 1 ? 'Episode' : 'Episodes'}',
                ),
              if (_detail!.status != null)
                _infoBadge(Icons.info_outline, _detail!.status!),
            ],
          ),
          if (_detail!.genres.isNotEmpty) const SizedBox(height: 8),
          if (_detail!.genres.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _detail!.genres
                  .map(
                    (g) => Chip(
                      label: Text(g.name, style: const TextStyle(fontSize: 12)),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildOverview() {
    if (_detail == null ||
        _detail!.overview == null ||
        _detail!.overview!.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Overview',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            _detail!.overview!,
            style: const TextStyle(color: AppTheme.textSecondary, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildCast() {
    if (_credits == null || _credits!.cast.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Cast',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 100,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _credits!.cast.take(10).length,
              itemBuilder: (context, index) {
                final cast = _credits!.cast[index];
                return Container(
                  width: 80,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: cast.profilePath != null
                            ? CachedNetworkImage(
                                imageUrl:
                                    '${AppConstants.profileSizeW185}${cast.profilePath}',
                                width: 50,
                                height: 50,
                                fit: BoxFit.cover,
                                placeholder: (_, __) => Container(
                                  width: 50,
                                  height: 50,
                                  color: AppTheme.darkGrey,
                                ),
                                errorWidget: (_, __, ___) => Container(
                                  width: 50,
                                  height: 50,
                                  color: AppTheme.darkGrey,
                                  child: const Icon(Icons.person, size: 24),
                                ),
                              )
                            : Container(
                                width: 50,
                                height: 50,
                                color: AppTheme.darkGrey,
                                child: const Icon(Icons.person, size: 24),
                              ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cast.name,
                        style: const TextStyle(fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      if (cast.character != null)
                        Text(
                          cast.character!,
                          style: const TextStyle(
                            fontSize: 9,
                            color: Colors.grey,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeasonSelector() {
    if (_totalSeasons <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Text(
            'Season: ',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          DropdownButton<int>(
            value: _selectedSeason <= _totalSeasons ? _selectedSeason : 1,
            dropdownColor: AppTheme.darkCard,
            items: List.generate(_totalSeasons, (i) {
              final seasonNum = i + 1;
              return DropdownMenuItem(
                value: seasonNum,
                child: Text('Season $seasonNum'),
              );
            }),
            onChanged: (value) {
              if (value != null) _loadSeasonEpisodes(value);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEpisodeTracker() {
    if (_isLoadingEpisodes) {
      return const EpisodeTrackerShimmer();
    }
    if (_episodes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'No episode data available',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    final watchedCount = _episodes
        .where((e) => _isEpisodeWatched(e.episodeNumber))
        .length;
    final progress = _episodes.length > 0
        ? watchedCount / _episodes.length
        : 0.0;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Season $_selectedSeason Episodes',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '$watchedCount/${_episodes.length} watched',
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: AppTheme.darkGrey,
              valueColor: const AlwaysStoppedAnimation(AppTheme.accentRed),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 12),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _episodes.length,
            itemBuilder: (context, index) {
              final episode = _episodes[index];
              final watched = _isEpisodeWatched(episode.episodeNumber);
              return Card(
                child: InkWell(
                  onTap: () => _toggleEpisode(episode.episodeNumber),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${episode.episodeNumber}.',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                episode.name ??
                                    'Episode ${episode.episodeNumber}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  decoration: watched
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: watched ? Colors.grey : Colors.white,
                                ),
                              ),
                              if (episode.airDate != null &&
                                  episode.airDate!.isNotEmpty)
                                Text(
                                  episode.airDate!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (episode.voteAverage > 0)
                          RatingBadge(rating: episode.voteAverage, size: 12),
                        const SizedBox(width: 8),
                        Icon(
                          watched
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: watched ? AppTheme.accentRed : Colors.grey,
                          size: 24,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSeasonChart() {
    final chartData = _episodes.where((e) => e.voteAverage > 0).toList();
    if (chartData.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Episode Ratings',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 2,
                  getDrawingHorizontalLine: (value) =>
                      FlLine(color: AppTheme.darkGrey, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      getTitlesWidget: (value, meta) => Text(
                        value.toStringAsFixed(0),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: chartData.length > 10
                          ? (chartData.length / 5).ceil().toDouble()
                          : 1,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt() - 1;
                        if (idx < 0 || idx >= chartData.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'E${chartData[idx].episodeNumber}',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 9,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 1,
                maxX: chartData.length.toDouble(),
                minY: 0,
                maxY: 10,
                lineBarsData: [
                  LineChartBarData(
                    spots: chartData
                        .asMap()
                        .entries
                        .map(
                          (e) =>
                              FlSpot(e.key.toDouble() + 1, e.value.voteAverage),
                        )
                        .toList(),
                    isCurved: true,
                    color: AppTheme.accentRed,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, barData, index) =>
                          FlDotCirclePainter(
                            radius: 4,
                            color: AppTheme.accentRed,
                            strokeWidth: 2,
                            strokeColor: Colors.white,
                          ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppTheme.accentRed.withValues(alpha: 0.15),
                    ),
                  ),
                ],
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (touchedSpots) => touchedSpots.map((spot) {
                      final idx = spot.spotIndex;
                      if (idx >= chartData.length) return null;
                      return LineTooltipItem(
                        'E${chartData[idx].episodeNumber}: ${spot.y.toStringAsFixed(1)}',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
