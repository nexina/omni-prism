import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:omni_prism/core/class/working_file.dart';
import 'package:omni_prism/core/config/app_settings.dart';
import 'package:omni_prism/core/di/injection_container.dart';
import 'package:omni_prism/features/gallery/presentation/pages/gallery_page.dart';
import 'package:omni_prism/features/about/presentation/pages/about_page.dart';
import 'package:omni_prism/features/settings/presentation/pages/settings_page.dart';
import 'package:omni_prism/features/image_viewer/presentation/pages/image_viewer_page.dart';
import 'package:omni_prism/features/image_viewer/presentation/bloc/image_viewer_bloc.dart';

/// Application router using GoRouter
class AppRouter {
  // Route names
  static const String homeRoute = '/';
  static const String imageViewerRoute = '/imageViewer';
  static const String galleryRoute = '/gallery';
  static const String aboutRoute = '/about';
  static const String settingsRoute = '/settings';
  static const String editImageRoute = '/editImage';

  // Route paths (same as names for simplicity)
  static const String homePath = homeRoute;
  static const String imageViewerPath = imageViewerRoute;
  static const String galleryPath = galleryRoute;
  static const String aboutPath = aboutRoute;
  static const String settingsPath = settingsRoute;
  static const String editImagePath = editImageRoute;

  /// Image the app was launched with; the router starts in the viewer when set.
  /// Must be assigned before [router] is first used.
  static WorkingFile? launchFile;

  /// The GoRouter instance
  static final GoRouter router = GoRouter(
    initialLocation: launchFile == null ? homePath : imageViewerPath,
    initialExtra: launchFile,
    redirect: (context, state) {
      final uri = state.uri;

      // Ignore external intents (Open With) - let them be handled by the platform
      if (uri.scheme == 'content' ||
          uri.scheme == 'file' ||
          uri.scheme == 'android.resource') {
        return homePath;
      }

      return null;
    },
    routes: [
      // Home route - Gallery page
      GoRoute(
        path: homePath,
        name: homeRoute,
        builder: (context, state) => const GalleryPage(),
      ),

      // Gallery route (explicit)
      GoRoute(
        path: galleryPath,
        name: galleryRoute,
        builder: (context, state) => const GalleryPage(),
      ),

      // Image Viewer route
      GoRoute(
        path: imageViewerPath,
        name: imageViewerRoute,
        pageBuilder: (context, state) {
          final workingFile = state.extra as WorkingFile;
          return NoTransitionPage(
            child: BlocProvider<ImageViewerBloc>(
              create: (_) => getIt<ImageViewerBloc>(),
              child: ImageViewerPage(
                workingFile: workingFile,
                startFullscreen: getIt<AppSettings>().openFullscreen,
              ),
            ),
          );
        },
      ),

      // About route
      GoRoute(
        path: aboutPath,
        name: aboutRoute,
        builder: (context, state) => const AboutPage(),
      ),

      // Settings route
      GoRoute(
        path: settingsPath,
        name: settingsRoute,
        pageBuilder: (context, state) {
          return const NoTransitionPage(child: SettingsPage());
        },
      ),

      // Edit Image route
      GoRoute(
        path: editImagePath,
        name: editImageRoute,
        builder: (context, state) {
          return const _PlaceholderPage(title: 'Edit Image');
        },
      ),
    ],
  );

  /// Navigate to image viewer with a working file
  static Future<void> navigateToImageViewer(WorkingFile file) {
    return router.pushNamed<void>(imageViewerRoute, extra: file);
  }

  /// Navigate to gallery
  static void navigateToGallery() {
    router.pushNamed(galleryRoute);
  }

  /// Navigate to about
  static void navigateToAbout() {
    router.pushNamed(aboutRoute);
  }

  /// Navigate to settings
  static void navigateToSettings() {
    router.pushNamed(settingsRoute);
  }

  /// Navigate to edit image
  static void navigateToEditImage() {
    router.pushNamed(editImageRoute);
  }

  /// Go back, or to the gallery if there is nothing to go back to
  static void goBack() {
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(homePath);
    }
  }
}

/// Placeholder page for routes not yet implemented
class _PlaceholderPage extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _PlaceholderPage({
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.construction, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
