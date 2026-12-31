import 'package:material_ui/material_ui.dart';

import '../ui/theme.dart';

class PlantCareApp extends StatelessWidget {
  const PlantCareApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PlantCare',
    theme: plantTheme(Brightness.light),
    darkTheme: plantTheme(Brightness.dark),
    home: const _FoundationPage(),
  );
}

/// Stands here until plants can be added.
class _FoundationPage extends StatelessWidget {
  const _FoundationPage();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(
                  Icons.local_florist_outlined,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text('PlantCare', style: text.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  'The planner is ready. Adding plants comes next.',
                  style: text.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
