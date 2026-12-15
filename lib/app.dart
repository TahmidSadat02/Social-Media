import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'core/constants/app_colors.dart';
import 'core/utils/tab_navigation_service.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/reset_password_screen.dart';
import 'features/feed/screens/feed_screen.dart';
import 'features/feed/screens/create_photo_post_screen.dart';
import 'features/profile/screens/profile_screen.dart';
import 'features/messages/screens/messages_screen.dart';
import 'features/search/screens/search_screen.dart';
import 'features/stories/screens/create_story_screen.dart';
import 'features/auth/controllers/auth_controller.dart';
import 'features/feed/controllers/feed_controller.dart';

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  int _currentTabIndex = 0;

  @override
  void initState() {
    super.initState();
    TabNavigationService.tabIndex.addListener(_syncTabFromService);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthController>().initialize();
    });
  }

  @override
  void dispose() {
    TabNavigationService.tabIndex.removeListener(_syncTabFromService);
    super.dispose();
  }

  void _syncTabFromService() {
    if (!mounted) {
      return;
    }
    setState(() {
      _currentTabIndex = TabNavigationService.tabIndex.value;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthController>(
      builder: (context, authController, _) {
        // Show password recovery screen when returning from a reset link
        if (authController.isPasswordRecovery) {
          return MaterialApp(
            key: const ValueKey('password_recovery'),
            home: const ResetPasswordScreen(),
            routes: {'/login': (context) => const LoginScreen()},
            theme: _buildTheme(),
            debugShowCheckedModeBanner: false,
          );
        }

        // Show login screen if not authenticated
        if (!authController.isAuthenticated) {
          return MaterialApp(
            key: const ValueKey('unauthenticated'),
            home: const LoginScreen(),
            routes: {'/login': (context) => const LoginScreen()},
            theme: _buildTheme(),
            debugShowCheckedModeBanner: false,
          );
        }

        // Show main app with bottom nav if authenticated
        return MaterialApp(
          key: ValueKey('authenticated_${authController.currentUser!.id}'),
          home: _MainApp(
            currentUserId: authController.currentUser!.id,
            currentTabIndex: _currentTabIndex,
            onTabChanged: (index) {
              setState(() {
                _currentTabIndex = index;
              });
              TabNavigationService.setTabIndex(index);
            },
          ),
          routes: {'/login': (context) => const LoginScreen()},
          theme: _buildTheme(),
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }

  ThemeData _buildTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        titleTextStyle: TextStyle(
          color: AppColors.text,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _MainApp extends StatefulWidget {
  final String currentUserId;
  final int currentTabIndex;
  final Function(int) onTabChanged;

  const _MainApp({
    required this.currentUserId,
    required this.currentTabIndex,
    required this.onTabChanged,
  });

  @override
  State<_MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<_MainApp> {
  late List<Widget> _screens;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _screens = [
      const FeedScreen(),
      const SearchScreen(),
      const SizedBox.shrink(),
      const MessagesScreen(),
      ProfileScreen(userId: widget.currentUserId),
    ];
  }

  Future<void> _handleCreatePhotoPostTap() async {
    final authController = context.read<AuthController>();
    final user = authController.currentUser;
    if (user == null) {
      return;
    }

    final pickedImages = await _imagePicker.pickMultiImage(imageQuality: 80);
    if (pickedImages.isEmpty || !mounted) {
      return;
    }

    final selectedImages = pickedImages.take(10).toList();

    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => CreatePhotoPostScreen(images: selectedImages),
      ),
    );

    if (created == true && mounted) {
      final messenger = ScaffoldMessenger.of(context);
      await context.read<FeedController>().loadPosts(user.id);
      if (!mounted) {
        return;
      }
      widget.onTabChanged(0);
      messenger.showSnackBar(
        const SnackBar(content: Text('Post shared successfully')),
      );
    }
  }

  Future<void> _handleCreateStoryTap() async {
    final authController = context.read<AuthController>();
    final user = authController.currentUser;
    if (user == null) {
      return;
    }

    final pickedImages = await _imagePicker.pickMultiImage(imageQuality: 85);
    if (pickedImages.isEmpty || !mounted) {
      return;
    }

    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder:
            (context) => CreateStoryScreen(
              initialImages: pickedImages.take(10).toList(),
            ),
      ),
    );

    if (created == true && mounted) {
      widget.onTabChanged(0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Story shared for 24 hours')),
      );
    }
  }

  void _showCreateMenu() {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.auto_awesome),
                title: const Text('Add Story'),
                subtitle: const Text('Images only • Disappears after 24 hours'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _handleCreateStoryTap();
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Create Post'),
                subtitle: const Text('Share photos to feed & profile'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _handleCreatePhotoPostTap();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(index: widget.currentTabIndex, children: _screens),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: widget.currentTabIndex,
        onTap: (index) {
          if (index == 2) {
            _showCreateMenu();
            return;
          }
          widget.onTabChanged(index);
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.accent,
        unselectedItemColor: AppColors.muted,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Search'),
          BottomNavigationBarItem(icon: Icon(Icons.add_circle), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.mail), label: 'Messages'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
