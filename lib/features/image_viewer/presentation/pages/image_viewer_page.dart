import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:omni_prism/core/class/working_file.dart';
import 'package:omni_prism/core/config/app_settings.dart';
import 'package:omni_prism/core/config/constants.dart';
import 'package:omni_prism/core/config/theme.dart';
import 'package:omni_prism/core/di/injection_container.dart';
import 'package:omni_prism/core/router/app_router.dart';
import 'package:omni_prism/core/utils/format_utils.dart';
import 'package:omni_prism/core/utils/path_utils.dart';
import 'package:omni_prism/core/utils/window_utils.dart';
import 'package:omni_prism/core/widgets/index.dart';
import 'package:omni_prism/features/image_viewer/data/models/image_item.dart';
import 'package:omni_prism/features/image_viewer/presentation/bloc/image_viewer_bloc.dart';
import 'package:omni_prism/features/image_viewer/presentation/bloc/image_viewer_event.dart';
import 'package:omni_prism/features/image_viewer/presentation/bloc/image_viewer_state.dart';
import 'package:omni_prism/features/image_viewer/presentation/widgets/index.dart';

/// Main image viewer page
class ImageViewerPage extends StatefulWidget {
  final WorkingFile workingFile;

  /// Opens in fullscreen, e.g. when launched directly with an image
  final bool startFullscreen;

  const ImageViewerPage({
    super.key,
    required this.workingFile,
    this.startFullscreen = false,
  });

  @override
  State<ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends State<ImageViewerPage> {
  PageController? _pageController;
  bool _isZoomed = false;

  /// Rotation of each turned image, by path. Only the view turns; the files
  /// are left as they are.
  final Map<String, int> _quarterTurns = {};

  /// Whether [_pageController] was made while only one image was listed
  bool _isPreviewController = false;

  /// Thumbnails wait for this, so they don't compete with the opened image
  bool _isOpenedImageDecoded = false;
  bool _isDecodeRequested = false;

  /// Whether this page made the window fullscreen
  bool _isWindowFullScreen = false;

  // share_plus cannot share files on Linux
  static bool get _canShare => !Platform.isLinux;

  @override
  void initState() {
    super.initState();
    final path = widget.workingFile.workingPath;
    final bloc = context.read<ImageViewerBloc>();
    bloc.add(
      LoadImages(
        folderPath: PathUtils.getDirectoryPath(path),
        initialPath: path,
      ),
    );
    if (widget.startFullscreen) bloc.add(const SetFullscreen(true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isDecodeRequested) return;
    _isDecodeRequested = true;
    // Shares the cache entry of the image on screen, so nothing decodes twice
    precacheImage(
      FileImage(File(widget.workingFile.workingPath)),
      context,
      // Formats like SVG fail here; the viewer draws them itself
      onError: (_, __) {},
    ).whenComplete(() {
      if (mounted) setState(() => _isOpenedImageDecoded = true);
    });
  }

  @override
  void dispose() {
    _pageController?.dispose();
    if (_isWindowFullScreen) WindowUtils.setFullScreen(false);
    super.dispose();
  }

  /// Makes the real window fullscreen along with the viewer
  void _setWindowFullScreen(bool value) {
    if (value == _isWindowFullScreen) return;
    _isWindowFullScreen = value;
    WindowUtils.setFullScreen(value);
  }

  void _rotate(int turns) {
    final path = context.read<ImageViewerBloc>().state.currentImage?.path;
    if (path == null) return;
    setState(() {
      _quarterTurns[path] = ((_quarterTurns[path] ?? 0) + turns) % 4;
    });
  }

  /// Black behind the viewer, if a normal window should not be see-through
  double _overlayOpacity(ImageViewerState state, double seeThrough) {
    final solid =
        !state.isFullscreen && !getIt<AppSettings>().transparentWindow;
    return solid ? 1 : seeThrough;
  }

  /// Keeps the PageView in step with the bloc's current index
  void _syncPage(int index) {
    final controller = _pageController;
    // A preview controller is replaced on the next build, not scrolled
    if (controller == null || !controller.hasClients || _isPreviewController) {
      return;
    }
    final page = controller.page?.round() ?? controller.initialPage;
    if (page == index) return;
    if ((page - index).abs() == 1) {
      controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    } else {
      controller.jumpToPage(index);
    }
  }

  void _onStateChanged(BuildContext context, ImageViewerState state) {
    _syncPage(state.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<ImageViewerBloc, ImageViewerState>(
          listenWhen: (prev, curr) =>
              prev.currentIndex != curr.currentIndex ||
              prev.images.length != curr.images.length,
          listener: _onStateChanged,
        ),
        BlocListener<ImageViewerBloc, ImageViewerState>(
          listenWhen: (prev, curr) => prev.isFullscreen != curr.isFullscreen,
          listener: (context, state) =>
              _setWindowFullScreen(state.isFullscreen),
        ),
        BlocListener<ImageViewerBloc, ImageViewerState>(
          listenWhen: (prev, curr) =>
              curr.error != null &&
              prev.error != curr.error &&
              curr.status == ImageViewerStatus.loaded,
          listener: (context, state) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(state.error!)));
          },
        ),
      ],
      child: BlocBuilder<ImageViewerBloc, ImageViewerState>(
        builder: (context, state) {
          switch (state.status) {
            case ImageViewerStatus.initial:
            case ImageViewerStatus.loading:
              return BackgroundBuilder(
                transparent: true,
                overlayOpacity: _overlayOpacity(state, 0.5),
                child: const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              );
            case ImageViewerStatus.empty:
              return _buildMessage(
                state,
                icon: Icons.image_not_supported_outlined,
                message: 'No images left in this folder',
              );
            case ImageViewerStatus.error:
              return _buildMessage(
                state,
                icon: Icons.error_outline,
                message: 'Error: ${state.error}',
              );
            case ImageViewerStatus.loaded:
              if (state.currentImage == null) {
                return _buildMessage(
                  state,
                  icon: Icons.image_not_supported_outlined,
                  message: 'Nothing to show',
                );
              }
              return _buildViewer(context, state);
          }
        },
      ),
    );
  }

  Widget _buildMessage(
    ImageViewerState state, {
    required IconData icon,
    required String message,
  }) {
    return BackgroundBuilder(
      transparent: true,
      overlayOpacity: _overlayOpacity(state, 0.5),
      child: Column(
        children: [
          ViewerAppBar(
            title: PathUtils.getFileName(widget.workingFile.path),
            onBack: AppRouter.goBack,
          ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 64, color: Colors.white54),
                  const SizedBox(height: 16),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
          const OmniFooter(),
        ],
      ),
    );
  }

  Widget _buildViewer(BuildContext context, ImageViewerState state) {
    final bloc = context.read<ImageViewerBloc>();
    final image = state.currentImage!;
    final showChrome = state.isVisible;

    // Once the folder is listed the opened image moves to its real index, so
    // start over there instead of scrolling past its neighbours
    final old = _pageController;
    if (old != null && _isPreviewController && !state.isScanning) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      _pageController = null;
    }
    if (_pageController == null) {
      _pageController = PageController(initialPage: state.currentIndex);
      _isPreviewController = state.isScanning;
    }

    final details = <String>[
      if (!state.isScanning) '${state.displayIndex} / ${state.totalImages}',
      if (image.creationTime.isNotEmpty) image.creationTime,
      if (image.size != null) FormatUtils.formatBytes(image.size!),
    ].join('  ·  ');

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            bloc.add(const NavigateNext()),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            bloc.add(const NavigatePrev()),
        const SingleActivator(LogicalKeyboardKey.delete): () =>
            _showDeleteDialog(context),
        const SingleActivator(LogicalKeyboardKey.keyR): () => _rotate(1),
        const SingleActivator(LogicalKeyboardKey.keyR, shift: true): () =>
            _rotate(-1),
        const SingleActivator(LogicalKeyboardKey.keyF): () =>
            bloc.add(const ToggleFullscreen()),
        const SingleActivator(LogicalKeyboardKey.f11): () =>
            bloc.add(const ToggleFullscreen()),
        const SingleActivator(LogicalKeyboardKey.keyI): () =>
            _showInfoDialog(context, image),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (state.isFullscreen) {
            bloc.add(const ToggleFullscreen());
          } else {
            AppRouter.goBack();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: BackgroundBuilder(
          transparent: true,
          overlayOpacity: _overlayOpacity(state, showChrome ? 0.5 : 0.85),
          child: Column(
            children: [
              if (showChrome)
                ViewerAppBar(
                  onBack: AppRouter.goBack,
                  title: image.title,
                  desc: details,
                  actions: _buildActions(context, state),
                ),
              Expanded(
                child: Stack(
                  children: [
                    PageView.builder(
                      key: ObjectKey(_pageController),
                      controller: _pageController,
                      physics: _isZoomed
                          ? const NeverScrollableScrollPhysics()
                          : const PageScrollPhysics(),
                      itemCount: state.images.length,
                      onPageChanged: (index) {
                        if (index != bloc.state.currentIndex) {
                          bloc.add(GoToIndex(index));
                        }
                      },
                      itemBuilder: (context, index) {
                        final item = state.images[index];
                        return ZoomableImage(
                          key: ValueKey(item.path),
                          imagePath: item.path,
                          quarterTurns: _quarterTurns[item.path] ?? 0,
                          onTap: () => bloc.add(const ToggleVisibility()),
                          onZoomChanged: (zoomed) {
                            if (zoomed != _isZoomed) {
                              setState(() => _isZoomed = zoomed);
                            }
                          },
                        );
                      },
                    ),
                    if (state.hasPrev)
                      _NavigationButton(
                        icon: Icons.chevron_left,
                        alignment: Alignment.centerLeft,
                        tooltip: 'Previous',
                        onPressed: () => bloc.add(const NavigatePrev()),
                      ),
                    if (state.hasNext)
                      _NavigationButton(
                        icon: Icons.chevron_right,
                        alignment: Alignment.centerRight,
                        tooltip: 'Next',
                        onPressed: () => bloc.add(const NavigateNext()),
                      ),
                  ],
                ),
              ),
              if (showChrome && state.totalImages > 1 && _isOpenedImageDecoded)
                ImageOverview(
                  imagePaths: state.images.map((e) => e.path).toList(),
                  currentIndex: state.currentIndex,
                  onImageTap: (index) => bloc.add(GoToIndex(index)),
                ),
              if (showChrome) const OmniFooter(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActions(BuildContext context, ImageViewerState state) {
    final bloc = context.read<ImageViewerBloc>();
    return [
      _ActionButton(
        icon: Icons.rotate_left,
        tooltip: 'Rotate left (Shift+R)',
        onPressed: () => _rotate(-1),
      ),
      _ActionButton(
        icon: Icons.rotate_right,
        tooltip: 'Rotate right (R)',
        onPressed: () => _rotate(1),
      ),
      if (_canShare)
        _ActionButton(
          icon: Icons.share,
          tooltip: 'Share',
          onPressed: () => bloc.add(const ShareCurrent()),
        ),
      _ActionButton(
        icon: Icons.info_outline,
        tooltip: 'Information (I)',
        onPressed: () => _showInfoDialog(context, state.currentImage!),
      ),
      _ActionButton(
        icon: state.isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
        tooltip: 'Fullscreen (F)',
        onPressed: () => bloc.add(const ToggleFullscreen()),
      ),
      _ActionButton(
        icon: Icons.delete_outline,
        tooltip: 'Delete (Del)',
        onPressed: () => _showDeleteDialog(context),
      ),
      // Fullscreen hides the window's own close button
      if (state.isFullscreen) ...[
        const SizedBox(width: 8),
        _ActionButton(
          icon: Icons.close,
          tooltip: 'Close',
          onPressed: WindowUtils.close,
        ),
      ],
    ];
  }

  /// Pixel size of an image as shown upright, or null if it can't be decoded
  Future<Size?> _dimensionsOf(String path) {
    final result = Completer<Size?>();
    final stream = FileImage(File(path)).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!result.isCompleted) {
          result.complete(Size(
            info.image.width.toDouble(),
            info.image.height.toDouble(),
          ));
        }
        info.dispose();
        stream.removeListener(listener);
      },
      onError: (_, __) {
        if (!result.isCompleted) result.complete(null);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return result.future;
  }

  void _showInfoDialog(BuildContext context, ImageItem image) {
    final dimensions = _dimensionsOf(image.path);
    final rows = <(String, String)>[
      ('Name', image.title),
      ('Folder', PathUtils.getDirectoryPath(image.path)),
      ('Type', PathUtils.getExtension(image.path).toUpperCase()),
      if (image.size != null) ('Size', FormatUtils.formatBytes(image.size!)),
      if (image.creationTime.isNotEmpty) ('Modified', image.creationTime),
    ];

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Information', style: AppTheme.dialogTitleStyle),
        content: SizedBox(
          width: 400,
          child: FutureBuilder<Size?>(
            future: dimensions,
            builder: (context, snapshot) {
              String pixels(double? value) {
                if (value != null) return '${value.round()} px';
                return snapshot.connectionState == ConnectionState.done
                    ? 'Not available'
                    : '…';
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (label, value) in [
                    ...rows,
                    ('Width', pixels(snapshot.data?.width)),
                    ('Height', pixels(snapshot.data?.height)),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 80,
                            child: Text(
                              label,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ),
                          Expanded(
                            child: SelectableText(
                              value,
                              style: AppTheme.dialogContentStyle,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close', style: AppTheme.buttonTextStyle),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(BuildContext context) {
    // Read the bloc here: the dialog route is outside this page's BlocProvider
    final bloc = context.read<ImageViewerBloc>();
    final image = bloc.state.currentImage;
    if (image == null) return;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'Delete "${image.title}"',
          overflow: TextOverflow.ellipsis,
          style: AppTheme.dialogTitleStyle,
        ),
        content: const Text(
          'This image will be deleted permanently. Are you sure?',
          style: AppTheme.dialogContentStyle,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel', style: AppTheme.buttonTextStyle),
          ),
          TextButton(
            onPressed: () {
              bloc.add(const DeleteCurrent());
              Navigator.of(dialogContext).pop();
            },
            child: Text(
              'Delete',
              style: AppTheme.buttonTextStyle.copyWith(
                color: const Color.fromARGB(255, 255, 137, 129),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// App bar action icon
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, color: Colors.white),
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }
}

/// Round previous/next button floating over the image
class _NavigationButton extends StatelessWidget {
  final IconData icon;
  final Alignment alignment;
  final String tooltip;
  final VoidCallback onPressed;

  const _NavigationButton({
    required this.icon,
    required this.alignment,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: AppConstants.paddingLarge),
        child: Material(
          color: Colors.black.withValues(alpha: 0.4),
          shape: const CircleBorder(),
          child: IconButton(
            icon: Icon(icon, color: Colors.white, size: 32),
            tooltip: tooltip,
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}
