import 'package:flutter/material.dart';
import 'package:omni_prism/core/config/app_settings.dart';
import 'package:omni_prism/core/di/injection_container.dart';
import 'package:omni_prism/core/widgets/index.dart';

/// Viewer preferences
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final AppSettings _settings = getIt<AppSettings>();

  @override
  Widget build(BuildContext context) {
    return BackgroundBuilder(
      child: Column(
        children: [
          const ViewerAppBar(title: 'Settings'),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                // A Material of its own, so the tiles can paint their ink
                child: Material(
                  type: MaterialType.transparency,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _tile(
                        title: 'Open images in fullscreen',
                        subtitle: 'Press F or Esc to switch while viewing',
                        value: _settings.openFullscreen,
                        onChanged: _settings.setOpenFullscreen,
                      ),
                      _tile(
                        title: 'Transparent background',
                        subtitle: 'In a normal window, show the desktop behind '
                            'the image. Turn off for pitch black.',
                        value: _settings.transparentWindow,
                        onChanged: _settings.setTransparentWindow,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const OmniFooter(),
        ],
      ),
    );
  }

  Widget _tile({
    required String title,
    required String subtitle,
    required bool value,
    required Future<void> Function(bool) onChanged,
  }) {
    return SwitchListTile(
      title: Text(title, style: const TextStyle(color: Colors.white)),
      subtitle: Text(subtitle, style: const TextStyle(color: Colors.white70)),
      value: value,
      onChanged: (value) {
        onChanged(value);
        setState(() {});
      },
    );
  }
}
