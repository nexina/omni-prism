import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:omni_prism/features/image_viewer/data/models/image_item.dart';
import 'package:omni_prism/features/image_viewer/domain/usecases/delete_image.dart';
import 'package:omni_prism/features/image_viewer/domain/usecases/get_images_in_folder.dart';
import 'package:omni_prism/features/image_viewer/domain/usecases/set_wallpaper.dart';
import 'package:omni_prism/features/image_viewer/domain/usecases/share_image.dart';
import 'image_viewer_event.dart';
import 'image_viewer_state.dart';

/// BLoC for managing image viewer state
class ImageViewerBloc extends Bloc<ImageViewerEvent, ImageViewerState> {
  final GetImagesInFolderUseCase _getImagesInFolder;
  final DeleteImageUseCase _deleteImage;
  final ShareImageUseCase _shareImage;
  final SetWallpaperUseCase _setWallpaper;

  ImageViewerBloc({
    required GetImagesInFolderUseCase getImagesInFolder,
    required DeleteImageUseCase deleteImage,
    required ShareImageUseCase shareImage,
    required SetWallpaperUseCase setWallpaper,
  })  : _getImagesInFolder = getImagesInFolder,
        _deleteImage = deleteImage,
        _shareImage = shareImage,
        _setWallpaper = setWallpaper,
        super(const ImageViewerState.initial()) {
    on<LoadImages>(_onLoadImages);
    on<NavigateNext>(_onNavigateNext);
    on<NavigatePrev>(_onNavigatePrev);
    on<GoToIndex>(_onGoToIndex);
    on<DeleteCurrent>(_onDeleteCurrent);
    on<ShareCurrent>(_onShareCurrent);
    on<ToggleFullscreen>(_onToggleFullscreen);
    on<SetFullscreen>(_onSetFullscreen);
    on<ToggleVisibility>(_onToggleVisibility);
    on<SetFolderPath>(_onSetFolderPath);
  }

  /// Loads images from a folder. A requested image is shown right away, and
  /// the rest of its folder is filled in once it has been read.
  Future<void> _onLoadImages(LoadImages event, Emitter<ImageViewerState> emit) async {
    final initialPath = event.initialPath;
    ImageItem? opened;

    if (initialPath == null) {
      emit(state.copyWith(status: ImageViewerStatus.loading));
    } else {
      opened = _itemFor(initialPath);
      emit(state.copyWith(
        status: ImageViewerStatus.loaded,
        folderPath: event.folderPath,
        images: [opened],
        currentIndex: 0,
        currentImage: opened,
        isScanning: true,
      ));
    }

    try {
      final images = List<ImageItem>.from(await _getImagesInFolder(event.folderPath));

      // Find initial index, keeping the requested file even if the folder
      // scan did not pick it up (e.g. unreadable folder or unknown extension)
      int initialIndex = event.initialIndex;
      if (opened != null) {
        initialIndex = images.indexWhere((e) => p.equals(e.path, opened!.path));
        // It may have been deleted while the folder was being read
        if (state.status == ImageViewerStatus.empty) {
          if (initialIndex != -1) images.removeAt(initialIndex);
          initialIndex = 0;
        } else if (initialIndex == -1) {
          images.insert(0, opened);
          initialIndex = 0;
        }
      }

      if (images.isEmpty) {
        emit(state.copyWith(
          status: ImageViewerStatus.empty,
          folderPath: event.folderPath,
          isScanning: false,
        ));
        return;
      }

      if (initialIndex < 0 || initialIndex >= images.length) {
        initialIndex = 0;
      }

      emit(state.copyWith(
        status: ImageViewerStatus.loaded,
        folderPath: event.folderPath,
        images: images,
        currentIndex: initialIndex,
        currentImage: images[initialIndex],
        isScanning: false,
      ));
    } catch (e) {
      // Keep showing the opened image if only its folder could not be read
      emit(state.copyWith(
        status: opened == null ? ImageViewerStatus.error : null,
        isScanning: false,
        error: e.toString(),
      ));
    }
  }

  /// Item for a single file, with its details when they can be read
  ImageItem _itemFor(String path) {
    final stat = FileStat.statSync(path);
    final exists = stat.type != FileSystemEntityType.notFound;
    return ImageItem.fromFile(
      path,
      modified: exists ? stat.modified : null,
      size: exists ? stat.size : null,
    );
  }

  /// Navigates to next image
  void _onNavigateNext(NavigateNext event, Emitter<ImageViewerState> emit) {
    if (state.status != ImageViewerStatus.loaded) return;
    if (state.currentIndex < state.images.length - 1) {
      final newIndex = state.currentIndex + 1;
      emit(state.copyWith(
        currentIndex: newIndex,
        currentImage: state.images[newIndex],
      ));
    }
  }

  /// Navigates to previous image
  void _onNavigatePrev(NavigatePrev event, Emitter<ImageViewerState> emit) {
    if (state.status != ImageViewerStatus.loaded) return;
    if (state.currentIndex > 0) {
      final newIndex = state.currentIndex - 1;
      emit(state.copyWith(
        currentIndex: newIndex,
        currentImage: state.images[newIndex],
      ));
    }
  }

  /// Goes to a specific index
  void _onGoToIndex(GoToIndex event, Emitter<ImageViewerState> emit) {
    if (state.status != ImageViewerStatus.loaded) return;
    if (event.index >= 0 && event.index < state.images.length) {
      emit(state.copyWith(
        currentIndex: event.index,
        currentImage: state.images[event.index],
      ));
    }
  }

  /// Deletes the current image
  Future<void> _onDeleteCurrent(DeleteCurrent event, Emitter<ImageViewerState> emit) async {
    if (state.status != ImageViewerStatus.loaded || state.currentImage == null) return;

    try {
      final deleted = await _deleteImage(state.currentImage!.path);
      if (!deleted) {
        emit(state.copyWith(error: 'Failed to delete image'));
        return;
      }

      // Remove from list
      final newImages = List<ImageItem>.from(state.images);
      newImages.removeAt(state.currentIndex);

      if (newImages.isEmpty) {
        emit(state.copyWith(
          status: ImageViewerStatus.empty,
          images: [],
          currentIndex: -1,
          currentImage: null,
        ));
        return;
      }

      // Adjust index
      int newIndex = state.currentIndex;
      if (newIndex >= newImages.length) {
        newIndex = newImages.length - 1;
      }

      emit(state.copyWith(
        images: newImages,
        currentIndex: newIndex,
        currentImage: newImages[newIndex],
      ));
    } catch (e) {
      emit(state.copyWith(error: e.toString()));
    }
  }

  /// Shares the current image
  Future<void> _onShareCurrent(ShareCurrent event, Emitter<ImageViewerState> emit) async {
    if (state.currentImage == null) return;

    try {
      await _shareImage(state.currentImage!.path, text: 'Share image via -');
    } catch (e) {
      emit(state.copyWith(error: 'Failed to share image: $e'));
    }
  }

  /// Toggles fullscreen mode
  void _onToggleFullscreen(ToggleFullscreen event, Emitter<ImageViewerState> emit) {
    emit(state.copyWith(isFullscreen: !state.isFullscreen));
  }

  /// Enters or leaves fullscreen mode
  void _onSetFullscreen(SetFullscreen event, Emitter<ImageViewerState> emit) {
    emit(state.copyWith(isFullscreen: event.fullscreen));
  }

  /// Toggles UI visibility
  void _onToggleVisibility(ToggleVisibility event, Emitter<ImageViewerState> emit) {
    emit(state.copyWith(isVisible: !state.isVisible));
  }

  /// Sets the folder path (for initial load from CLI args)
  void _onSetFolderPath(SetFolderPath event, Emitter<ImageViewerState> emit) {
    // This is handled by LoadImages event
  }
}