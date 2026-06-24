import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'features/home/home_screen.dart';
import 'features/search/search_screen.dart';
import 'features/tracker/tracker_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/detail/detail_screen.dart';
import 'services/database_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');

  await DatabaseService.init();

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          Brightness.light, // set status bar icon color to white
    ),
  );

  runApp(const WatchLogApp());
}

class WatchLogApp extends StatelessWidget {
  const WatchLogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      child: MaterialApp(
      title: 'WatchLog',
      debugShowCheckedModeBanner:
          false, // Remove debug banner in the top right corner
      theme: AppTheme.darkTheme,
      home: const MainShell(),
      onGenerateRoute: (settings) {
        if (settings.name == '/detail') {
          final args = settings.arguments as Map<String, dynamic>;
          return MaterialPageRoute(
            builder: (_) => DetailScreenWrapper(
              id: args['id'] as int,
              type: args['type'] as String,
              title: args['title'] as String,
            ),
          );
        }
        return null;
      },
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    HomeScreen(),
    SearchScreen(),
    TrackerScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ), // shows only one child at a time based on _currentIndex, but keeps all 4 widgets alive in memory — so when you switch tabs, the previous screen doesn't lose its scroll position, search results, or watchlist state
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          // items are connected with _screens, index takes items order as index for _screens
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Search'),
          BottomNavigationBarItem(
            icon: Icon(Icons.library_books),
            label: 'My List',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class DetailScreenWrapper extends StatelessWidget {
  final int id;
  final String type;
  final String title;

  const DetailScreenWrapper({
    super.key,
    required this.id,
    required this.type,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return DetailScreen(
      key: ValueKey('$type-$id'),
      id: id,
      type: type,
      title: title,
    );
  }
}
