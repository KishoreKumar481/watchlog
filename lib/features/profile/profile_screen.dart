import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/theme.dart';
import '../../models/watch_entry.dart';
import '../../providers/watchlist_providers.dart';
import '../../providers/auth_providers.dart';
import '../../services/database_service.dart';
import '../auth/auth_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  List<WatchEntry> get _entries => ref.watch(watchlistProvider);

  Widget _buildAuthSection() {
    final authState = ref.watch(authStateProvider);
    final user = authState.valueOrNull;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              user != null ? Icons.cloud_done : Icons.cloud_off,
              color: user != null ? Colors.green : Colors.grey,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user != null ? 'Synced to Cloud' : 'Local Only',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (user != null)
                    Text(
                      user.email ?? '',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: user != null
                  ? () => ref.read(authProvider).signOut()
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AuthScreen(),
                      ),
                    ),
              child: Text(user != null ? 'Sign Out' : 'Sign In'),
            ),
          ],
        ),
      ),
    );
  }

  List<WatchEntry> _getRecent() {
    final watched = _entries
        .where((e) => e.status == 'completed' || e.watchedEpisodeCount > 0)
        .toList();
    watched.sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    return watched.take(10).toList();
  }

  @override
  Widget build(BuildContext context) {
    final recent = _getRecent();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'Export CSV',
            onPressed: _exportCsv,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAuthSection(),
            const SizedBox(height: 16),
            _buildStatsHeader(),
            const SizedBox(height: 24),
            _buildGenreChart(),
            const SizedBox(height: 24),
            _buildRecentlyWatched(recent),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsHeader() {
    final db = DatabaseService.instance;
    final authState = ref.watch(authStateProvider);
    final user = authState.valueOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: AppTheme.accentRed,
              child: const Icon(Icons.person, size: 40, color: Colors.white),
            ),
            const SizedBox(height: 12),
            Text(
              user?.userMetadata?['username'] as String? ?? 'WatchLog User',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            // Text(
            //   '${_entries.length} titles in library',
            //   style: TextStyle(color: Colors.grey),
            // ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildStatItem(
                  Icons.movie,
                  '${db.totalMoviesWatched}',
                  'Movies',
                ),
                _buildStatItem(
                  Icons.tv,
                  '${db.totalEpisodesWatched}',
                  'Episodes',
                ),
                _buildStatItem(
                  Icons.timer,
                  _formatTime(db.totalWatchTimeMinutes),
                  'Watch Time',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: AppTheme.accentRed, size: 28),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  String _formatTime(int minutes) {
    if (minutes < 60) return '${minutes}m';
    if (minutes < 1440) {
      final hours = minutes ~/ 60;
      final mins = minutes % 60;
      if (mins == 0) return '${hours}h';
      return '${hours}h ${mins}m';
    }
    if (minutes < 525600) {
      final days = minutes ~/ 1440;
      final hours = (minutes % 1440) ~/ 60;
      if (hours == 0) return '${days}d';
      return '${days}d ${hours}h';
    }
    final years = minutes ~/ 525600;
    final days = (minutes % 525600) ~/ 1440;
    if (days == 0) return '${years}y';
    return '${years}y ${days}d';
  }

  Widget _buildGenreChart() {
    final genreCounts = DatabaseService.instance.getGenreCounts(_entries);
    if (genreCounts.isEmpty) return const SizedBox.shrink();

    final colors = [
      Colors.orange,
      Colors.blue,
      Colors.green,
    ];
    int colorIndex = 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Content by Type',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: Row(
                children: [
                  Expanded(
                    child: PieChart(
                      PieChartData(
                        sections: genreCounts.entries.map((entry) {
                          final c = colors[colorIndex % colors.length];
                          colorIndex++;
                          return PieChartSectionData(
                            value: entry.value.toDouble(),
                            title: '${entry.value}',
                            color: c,
                            radius: 60,
                            titleStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          );
                        }).toList(),
                        centerSpaceRadius: 40,
                        sectionsSpace: 2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: genreCounts.entries.map((entry) {
                      final c =
                          colors[(genreCounts.keys.toList().indexOf(
                                entry.key,
                              )) %
                              colors.length];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${entry.key} (${entry.value})',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentlyWatched(List<WatchEntry> recent) {
    if (recent.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Recent',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...List.generate(recent.length.clamp(0, 5), (index) {
          final entry = recent[index];
          return ListTile(
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: entry.posterPath != null
                  ? CachedNetworkImage(
                      imageUrl:
                          'https://image.tmdb.org/t/p/w92${entry.posterPath}',
                      width: 40,
                      height: 60,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        width: 40,
                        height: 60,
                        color: AppTheme.darkGrey,
                      ),
                      errorWidget: (_, __, ___) => Container(
                        width: 40,
                        height: 60,
                        color: AppTheme.darkGrey,
                        child: const Icon(Icons.movie, size: 20),
                      ),
                    )
                  : Container(
                      width: 40,
                      height: 60,
                      color: AppTheme.darkGrey,
                      child: const Icon(Icons.movie, size: 20),
                    ),
            ),
            title: Text(
              entry.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              entry.progressText,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            trailing: Text(
              '${entry.lastUpdated.day}/${entry.lastUpdated.month}',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _exportCsv() async {
    if (_entries.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No entries to export')));
      return;
    }

    try {
      final buffer = StringBuffer();
      buffer.writeln(
        'TMDB ID,Type,Title,Status,IMDB Rating,Episodes Watched,Date Added',
      );
      for (final entry in _entries) {
        buffer.writeln(
          '${entry.tmdbId},${entry.type},"${entry.title}",${entry.status},${entry.imdbRating},${entry.watchedEpisodeCount},${entry.dateAdded.toIso8601String()}',
        );
      }

      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/watchlog_export.csv');
      await file.writeAsString(buffer.toString());

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Exported to ${file.path}')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }
}
