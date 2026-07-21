import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme.dart';
import 'features/home/home_screen.dart';
import 'features/search/search_screen.dart';
import 'features/tracker/tracker_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/detail/detail_screen.dart';
import 'features/auth/auth_screen.dart';
import 'services/database_service.dart';
import 'providers/nav_providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');

  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    publishableKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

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

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  final List<Widget> _screens = const [
    HomeScreen(),
    SearchScreen(),
    TrackerScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _maybeShowAuthOnFirstLaunch(),
    );
  }

  // On the very first launch, present the auth screen on top of the app so the
  // user can sign in or skip into guest mode. Only ever shown once.
  Future<void> _maybeShowAuthOnFirstLaunch() async {
    final db = DatabaseService.instance;
    if (!db.isFirstLaunch) return;
    await db.markOnboardingSeen();
    if (Supabase.instance.client.auth.currentUser != null) return;
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(bottomNavIndexProvider);
    return Scaffold(
      body: IndexedStack(
        index: currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: (index) => ref.read(bottomNavIndexProvider.notifier).state = index,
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
