<div align="center">

<img src="assets/icons/icon_300.png" alt="Omni Prism icon" width="128">

# Omni Prism

A free, open-source image viewer and gallery for your desktop, built with Flutter.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![omni-prism](https://snapcraft.io/omni-prism/badge.svg)](https://snapcraft.io/omni-prism)

[Download](#download) • [Screenshots](#screenshots) • [Features](#features) • [Build](#building-from-source) • [Contribute](#contributing) • [Issues](https://github.com/nexina/omni-prism/issues)

</div>

## About

Omni Prism is a fast, distraction-free image viewer. Open a picture from your file manager and it appears right away, with the rest of its folder a key press away. Or use the gallery to browse the folders you choose.

The project is under active development. Bug reports and ideas are welcome.

## Screenshots

| Gallery | Viewer |
| --- | --- |
| ![Gallery grouped by folder](docs/screenshots/gallery.png) | ![Image viewer with thumbnail strip](docs/screenshots/viewer.png) |

## Features

- Views JPEG, PNG, GIF, WEBP, BMP, ICO and SVG images
- Gallery that scans your chosen folders and groups images by folder, month or year
- Opens images directly from your file manager
- Fullscreen viewing, or a see-through window that shows your desktop behind the image
- Zoom, rotate (the file is left unchanged) and a thumbnail strip
- Image information: size, dimensions and modified date
- Delete from the viewer, with a confirmation first
- Share (not available on Linux)

## Keyboard shortcuts

These work in the image viewer.

| Key | Action |
| --- | --- |
| <kbd>←</kbd> / <kbd>→</kbd> | Previous / next image |
| <kbd>R</kbd> / <kbd>Shift</kbd>+<kbd>R</kbd> | Rotate right / left |
| <kbd>F</kbd> or <kbd>F11</kbd> | Toggle fullscreen |
| <kbd>I</kbd> | Image information |
| <kbd>Delete</kbd> | Delete the image (permanent) |
| <kbd>Esc</kbd> | Leave fullscreen, or go back |

## Download

| Platform | How to get it |
| --- | --- |
| Linux | [Snap Store](https://snapcraft.io/omni-prism): `sudo snap install omni-prism` |
| Windows | [Build from source](#building-from-source). The [GitHub release](https://github.com/nexina/omni-prism/releases) is an old 0.0.1 preview. |

The Snap Store version can be older than the code on `master`, so some features listed here may not be in it yet.

To browse USB drives with the snap, allow it once:

```bash
sudo snap connect omni-prism:removable-media
```

## Building from source

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel) with desktop support for your system.

On Debian or Ubuntu, install the Linux build tools first:

```bash
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev
```

On Windows, install Visual Studio with the **Desktop development with C++** workload.

Then clone and run:

```bash
git clone https://github.com/nexina/omni-prism.git
cd omni-prism
flutter pub get
flutter run -d linux    # or: -d windows
```

For a release build, use `flutter build linux --release` or `flutter build windows --release`. Store packaging is covered in [docs/RELEASING.md](docs/RELEASING.md).

The repository also has Android, iOS, macOS and web folders, but those platforms are not released or supported yet.

## Project layout

```
lib/
├── core/        shared config, routing, dependency injection, widgets
└── features/    gallery, image_viewer, settings, about
test/            unit and widget tests
```

State is managed with [flutter_bloc](https://pub.dev/packages/flutter_bloc).

## Contributing

Contributions of all sizes are welcome: bug reports, ideas, documentation and code.

- **Found a bug or have an idea?** [Open an issue](https://github.com/nexina/omni-prism/issues). For bugs, include your operating system, the app version and the steps to reproduce.
- **Want to change the code?** Fork the repository, create a branch and open a pull request. For larger changes, open an issue first so we can agree on the approach.

Before opening a pull request, run these. Tests should pass, and your change should add no new analyzer issues:

```bash
flutter analyze
flutter test
```

[TODO.md](TODO.md) lists open work.

## Contributors

[![Contributors](https://contrib.rocks/image?repo=nexina/omni-prism)](https://github.com/nexina/omni-prism/graphs/contributors)

## License

Omni Prism is released under the [MIT License](LICENSE) © 2026 NEXINA.

The bundled Inria Sans font is licensed under the [SIL Open Font License](assets/fonts/Inria_Sans/OFL.txt).
