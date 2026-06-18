import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../core/shared_widgets.dart';
import '../../models/watch_entry.dart';
import '../../services/database_service.dart';
import '../../core/constants.dart';

class TrackerScreen extends StatefulWidget {
  const TrackerScreen({super.key});

  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseService _dbService = DatabaseService.instance;
  List<WatchEntry> _entries = [];
  bool _isLoading = true;
  String _sortBy = 'dateAdded';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging)
        setState(() {}); // empty {} means just rebuild the widget
    });
    _loadEntries();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadEntries() {
    setState(() {
      _entries = _dbService
          .getAll(); // every single item the user has ever added to their watchlist, regardless of status.
      _isLoading = false;
    });
  }

  List<WatchEntry> _getFilteredEntries() {
    final statuses = ['watching', 'completed', 'plan_to_watch', 'dropped'];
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
    await _dbService.delete(entry);
    _loadEntries();
  }

  //
  Future<void> _changeStatus(WatchEntry entry, String newStatus) async {
    await _dbService.updateStatus(entry.tmdbId, newStatus);
    _loadEntries();
  }

  @override
  Widget build(BuildContext context) {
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
            Tab(text: 'Watching'),
            Tab(text: 'Completed'),
            Tab(text: 'Planned'),
            Tab(text: 'Dropped'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _entries.isEmpty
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
          : RefreshIndicator(
              onRefresh: () async => _loadEntries(),
              child: _buildList(),
            ),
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
      itemBuilder: (context, index) {
        final entry = entries[index];
        return _buildListItem(entry);
      },
    );
  }

  Widget _buildListItem(WatchEntry entry) {
    return Dismissible(
      key: Key(entry.tmdbId + entry.status),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        color: AppTheme.accentRed,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      direction: DismissDirection.endToStart,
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
                          const SizedBox(width: 8),
                          Text(
                            entry.progressText,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      if (entry.type != 'movie') ...[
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
                        const SizedBox(height: 4),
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
                    if (entry.status != 'watching')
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
                        child: Text('Plan to Watch'),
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
