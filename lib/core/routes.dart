import 'package:flutter/material.dart';
import '../features/camera/camera_screen.dart';
import '../features/collection/collection_screen.dart';
import '../features/home/home_screen.dart';

class AppRoutes {
  static const home = '/';
  static const camera = '/camera';
  static const collection = '/collection';

  static final Map<String, WidgetBuilder> table = {
    home: (_) => const HomeScreen(),
    camera: (_) => const CameraScreen(),
    collection: (_) => const CollectionScreen(),
  };
}