import 'package:flutter/material.dart';
import '../features/camera/camera_screen.dart';
import '../features/collection/collection_screen.dart';
import '../features/home/home_screen.dart';
import '../features/splash/splash_screen.dart';

class AppRoutes {
  static const splash = '/';
  static const home = '/home';
  static const camera = '/camera';
  static const collection = '/collection';

  static final Map<String, WidgetBuilder> table = {
    splash: (_) => const SplashScreen(),
    home: (_) => const HomeScreen(),
    camera: (_) => const CameraScreen(),
    collection: (_) => const CollectionScreen(),
  };
}