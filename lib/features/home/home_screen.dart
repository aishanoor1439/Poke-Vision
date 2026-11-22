import 'package:flutter/material.dart';
import '../../core/routes.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.travel_explore, size: 96),
              const SizedBox(height: 16),
              Text(
                'PiekieVision',
                textAlign: TextAlign.center,
                style: text.displaySmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Discover the world around you!',
                textAlign: TextAlign.center,
                style: text.titleMedium,
              ),
              const SizedBox(height: 40),
              ElevatedButton.icon(
                onPressed: () => Navigator.pushNamed(context, AppRoutes.camera),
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
    );
  }
}