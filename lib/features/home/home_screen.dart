import 'package:flutter/material.dart';
import '../../core/routes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/buddy_face.dart';
import '../parent/parent_corner.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final white = ElevatedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: AppTheme.orange,
    );
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppTheme.orangeGradient),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 180,
                          height: 180,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(color: AppTheme.lens, width: 8),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 14,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Center(child: BuddyFace(size: 134)),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Poke\u2019Vision',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                                color: Color(0x55000000),
                                offset: Offset(0, 4),
                                blurRadius: 6),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Discover the world around you!',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 17, color: Colors.white),
                      ),
                      const SizedBox(height: 36),
                      ElevatedButton.icon(
                        style: white,
                        onPressed: () =>
                            Navigator.pushNamed(context, AppRoutes.camera),
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Find something!'),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        style: white,
                        onPressed: () =>
                            Navigator.pushNamed(context, AppRoutes.collection),
                        icon: const Icon(Icons.menu_book),
                        label: const Text('My Collection'),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  tooltip: 'Grown-ups only',
                  icon: const Icon(Icons.lock_outline, color: Colors.white),
                  onPressed: () => openParentCorner(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}