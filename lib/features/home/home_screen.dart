import 'package:flutter/material.dart';
import '../../core/routes.dart';
import '../parent/parent_corner.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.travel_explore, size: 96),
                    const SizedBox(height: 16),
                    Text(
                      'Poke\u2019Vision',
                      textAlign: TextAlign.center,
                      style: text.displaySmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Discover the world around you!',
                      textAlign: TextAlign.center,
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 40),
                    ElevatedButton.icon(
                      onPressed: () =>
                          Navigator.pushNamed(context, AppRoutes.camera),
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Find something!'),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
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
                icon: const Icon(Icons.lock_outline),
                onPressed: () => openParentCorner(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}