import 'package:flutter/material.dart';
import 'package:omni_prism/core/di/injection_container.dart';
import 'package:omni_prism/core/router/app_router.dart';
import 'package:omni_prism/core/utils/launch_args.dart';
import 'package:omni_prism/omni_prism_app.dart';

/// Application entry point
void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  await init();

  // An image passed via launch arguments is opened directly, without building
  // the gallery first
  AppRouter.launchFile = await resolveLaunchFile(args);

  runApp(const OmniPrismApp());
}
