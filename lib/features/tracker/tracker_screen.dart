import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../core/shared_widgets.dart';
import '../../models/watch_entry.dart';
import '../../providers/watchlist_providers.dart';
import '../../providers/tmdb_providers.dart';
import '../../providers/nav_providers.dart';
import '../../core/constants.dart';

class TrackerScreen extends ConsumerStatefulWidget {
  const TrackerScreen({super.key});

  @override
  ConsumerState<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends ConsumerState<TrackerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _sortBy = 'dateAdded';
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>?
  _snackBarController;
  Timer? _snackBarTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.index = ref.read(trackerTabIndexProvider);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        ref.read(trackerTabIndexProvider.notifier).state = _tabController.index;
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _snackBarTimer?.cancel();
    _snackBarController?.close();
    _tabController.dispose();
    super.dispose();
  }

  List<WatchEntry> get _entries => ref.watch(watchlistProvider);

  List<WatchEntry> _getFilteredEntries() {
    final statuses = ['plan_to_watch', 'watching', 'completed', 'dropped'];
    final currentStatus = statuses[_tabController.index];
    var filtered = _entries.where((e) => e.status == currentStatus).toList();

    switch (_sortBy) {
      case 'dateAdded':
        filtered.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
        break;
      case 'rating':
        filtered.sort((a, b) => b.imdbRating.compareTo(a.imdbRating));
        break;
      case 'title':
        filtered.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
      case 'progress':
        filtered.sort(
          (a, b) => b.watchedEpisodeCount.compareTo(a.watchedEpisodeCount),
        );
        break;
    }
    return filtered;
  }

  Future<void> _deleteEntry(WatchEntry entry) async {
    final saved = entry;
    await ref.read(watchlistProvider.notifier).delete(entry);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    _snackBarController = messenger.showSnackBar(
      SnackBar(
        content: Text('Removed from ${AppConstants.statusLabel(saved.status)}'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: AppTheme.accentRed,
          onPressed: () {
            _snackBarTimer?.cancel();
            _snackBarController?.close();
            ref.read(watchlistProvider.notifier).addOrUpdate(saved);
          },
        ),
      ),
    );
    _snackBarTimer = Timer(const Duration(seconds: 4), () {
      _snackBarController?.close();
    });
  }

  Future<void> _changeStatus(WatchEntry entry, String newStatus) async {
    if (newStatus == 'plan_to_watch' && entry.type != 'movie') {
      entry.episodeWatchedMap = {};
    }
    if (newStatus == 'completed' && entry.type != 'movie') {
      final tmdbService = ref.read(tmdbServiceProvider);
      final tmdbId = int.tryParse(entry.tmdbId) ?? 0;
      try {
        final detail = await tmdbService.getDetail(tmdbId, type: 'tv');
        if (detail.seasons.isNotEmpty) {
          final allEpisodes = <String, bool>{};
          for (final season in detail.seasons) {
            if (season.seasonNumber == 0) continue;
            for (int e = 1; e <= season.episodeCount; e++) {
              allEpisodes['S${season.seasonNumber}E$e'] = true;
            }
          }
          entry.episodeWatchedMap = allEpisodes;
        }
      } catch (_) {
        // fall through — mark completed without episode data
      }
    }
    await ref.read(watchlistProvider.notifier).updateStatus(entry, newStatus);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(trackerTabIndexProvider, (_, next) {
      if (next != _tabController.index) {
        _tabController.index = next;
      }
    });
    return Scaffold(
      appBar: AppBar(
        title: const Text('My List'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            onSelected: (value) => setState(() {
              _sortBy = value;
            }),
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'dateAdded',
                child: Text('Date Added'),
              ),
              const PopupMenuItem(value: 'rating', child: Text('Rating')),
              const PopupMenuItem(value: 'title', child: Text('Title')),
              const PopupMenuItem(value: 'progress', child: Text('Progress')),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: false,
          indicatorColor: AppTheme.accentRed,
          labelColor: AppTheme.accentRed,
          unselectedLabelColor: AppTheme.textSecondary,
          tabs: const [
            Tab(text: 'Watchlist'),
            Tab(text: 'Watching'),
            Tab(text: 'Completed'),
            Tab(text: 'Dropped'),
          ],
        ),
      ),
      body: _entries.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.library_books_outlined,
                    color: Colors.grey,
                    size: 64,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Your watchlist is empty',
                    style: TextStyle(color: Colors.grey),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Search and add movies or series',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          : RefreshIndicator(onRefresh: () async {}, child: _buildList()),
    );
  }

  Widget _buildList() {
    final entries = _getFilteredEntries();
    if (entries.isEmpty) {
      return Center(
        child: Text(
          'No ${AppConstants.statusLabels[_tabController.index]} items',
          style: const TextStyle(color: Colors.grey),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: entries.length,
      itemBuilder: (context, index) => _buildListItem(entries[index]),
    );
  }

  Widget _buildListItem(WatchEntry entry) {
    return Dismissible(
      key: Key(entry.tmdbId + entry.status),
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        decoration: BoxDecoration(
          color: AppTheme.accentRed,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      secondaryBackground: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppTheme.accentRed,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => _deleteEntry(entry),
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            final type = entry.type == 'movie' ? 'movie' : 'tv';
            Navigator.pushNamed(
              context,
              '/detail',
              arguments: {
                'id': int.tryParse(entry.tmdbId) ?? 0,
                'type': type,
                'title': entry.title,
              },
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                MediaPoster(
                  posterPath: entry.posterPath,
                  width: 60,
                  height: 90,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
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
                              entry.type.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                          if (entry.status != 'plan_to_watch') ...[
                            const SizedBox(width: 8),
                            Text(
                              DateFormat.yMMMd().format(
                                entry.status == 'completed'
                                    ? (entry.completedDate ?? entry.lastUpdated)
                                    : entry.lastUpdated,
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (entry.status == 'plan_to_watch')
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            DateFormat.yMMMd().format(entry.dateAdded),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      if (entry.type != 'movie' &&
                          entry.status != 'plan_to_watch') ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              '${entry.watchedEpisodeCount} eps watched',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (entry.imdbRating > 0) ...[
                        SizedBox(
                          height:
                              entry.type == 'movie' ||
                                  entry.status == 'plan_to_watch'
                              ? 8
                              : 4,
                        ),
                        RatingBadge(
                          rating: entry.imdbRating,
                          size: 12,
                          color: AppTheme.imdbYellow,
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.grey),
                  onSelected: (value) => _changeStatus(entry, value),
                  itemBuilder: (_) => [
                    if (entry.status != 'watching' && entry.type != 'movie')
                      const PopupMenuItem(
                        value: 'watching',
                        child: Text('Watching'),
                      ),
                    if (entry.status != 'completed')
                      const PopupMenuItem(
                        value: 'completed',
                        child: Text('Completed'),
                      ),
                    if (entry.status != 'plan_to_watch')
                      const PopupMenuItem(
                        value: 'plan_to_watch',
                        child: Text('Watchlist'),
                      ),
                    if (entry.status != 'dropped')
                      const PopupMenuItem(
                        value: 'dropped',
                        child: Text('Dropped'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
