import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/pictures.dart';
import '../../ui/theme.dart';
import 'google_sign_in_button.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    required this.onStart,
    required this.onBackup,
    this.onGoogle,
    this.onEmail,
    this.onRestore,
    this.onRetry,
    this.isCloudAvailable = false,
    this.isSignedIn = false,
    this.showRestore = false,
    this.isBusy = false,
    this.message,
    super.key,
  });

  final bool isCloudAvailable;
  final bool isSignedIn;
  final bool showRestore;
  final bool isBusy;
  final String? message;
  final VoidCallback? onGoogle;
  final VoidCallback? onEmail;
  final VoidCallback? onRestore;
  final VoidCallback? onRetry;
  final VoidCallback? onStart;
  final VoidCallback? onBackup;

  @override
  Widget build(BuildContext context) {
    final colours = PlantColours.of(context);
    final text = Theme.of(context).textTheme;
    final viewport = MediaQuery.sizeOf(context);
    final side = math.max(22.0, (viewport.width - 460) / 2);
    final largeType = MediaQuery.textScalerOf(context).scale(16) >= 24;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        systemNavigationBarColor: colours.page,
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.light
            ? Brightness.dark
            : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: colours.heroLow,
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colours.hero, colours.heroLow],
            ),
          ),
          child: CustomPaint(
            painter: const _Waves(),
            child: LayoutBuilder(
              builder: (context, bounds) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: bounds.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: SafeArea(
                            bottom: false,
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  side,
                                  28,
                                  side,
                                  32,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ExcludeSemantics(
                                      child: SizedBox(
                                        height: largeType
                                            ? 96
                                            : (viewport.height * 0.26)
                                                  .clamp(104, 206)
                                                  .toDouble(),
                                        child: const FittedBox(
                                          child: _GardenCards(),
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: largeType ? 12 : 24),
                                    Semantics(
                                      header: true,
                                      child: Text(
                                        'Know when to water',
                                        textAlign: TextAlign.center,
                                        style: text.headlineMedium?.copyWith(
                                          fontSize: 28,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Water and feed your plants on the right days.',
                                      textAlign: TextAlign.center,
                                      style: text.bodyLarge?.copyWith(
                                        color: const Color(0xFFE4F2E9),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colours.page,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(30),
                            ),
                          ),
                          child: SafeArea(
                            top: false,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(side, 24, side, 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (isBusy) ...[
                                    const LinearProgressIndicator(),
                                    const SizedBox(height: 12),
                                  ],
                                  if (message case final problem?) ...[
                                    Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        problem,
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  if (onRetry != null)
                                    TextButton(
                                      onPressed: onRetry,
                                      child: const Text('Retry sign-in'),
                                    )
                                  else if (isCloudAvailable && !isSignedIn) ...[
                                    GoogleSignInButton(onPressed: onGoogle),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Save or restore your garden online',
                                      textAlign: TextAlign.center,
                                      style: text.bodySmall,
                                    ),
                                    const SizedBox(height: 14),
                                  ] else if (showRestore) ...[
                                    OutlinedButton(
                                      onPressed: onRestore,
                                      child: const Text(
                                        'Restore from your account',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                  FilledButton.tonal(
                                    onPressed: onStart,
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(48, 52),
                                    ),
                                    child: Text(
                                      isSignedIn
                                          ? 'Continue to my garden'
                                          : 'Start without an account',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (isCloudAvailable &&
                                      !isSignedIn &&
                                      onRetry == null)
                                    TextButton(
                                      onPressed: onEmail,
                                      child: const Text('Continue with email'),
                                    ),
                                  TextButton(
                                    onPressed: onBackup,
                                    child: const Text('I have a backup file'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GardenCards extends StatelessWidget {
  const _GardenCards();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 240,
    height: 174,
    child: Stack(
      children: [
        Positioned(
          left: 15,
          top: 18,
          child: _Card(colour: const Color(0xFFB6D485), angle: -0.23),
        ),
        Positioned(
          left: 34,
          top: 24,
          child: _Card(colour: const Color(0xFFEAC177), angle: -0.08),
        ),
        Positioned(
          left: 44,
          top: 44,
          child: _Card(
            colour: const Color(0xFFF4E8CD),
            angle: 0.12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Picture('potted_plant', size: 90),
                const SizedBox(width: 9),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Picture('sun', size: 30),
                    SizedBox(height: 5),
                    Picture('droplet', size: 26),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.colour, required this.angle, this.child});

  final Color colour;
  final double angle;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle,
    child: Container(
      width: 177,
      height: 112,
      decoration: BoxDecoration(
        color: colour,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x280C3020),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    ),
  );
}

class _Waves extends CustomPainter {
  const _Waves();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x17FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (double y = -32; y < size.height + 32; y += 12) {
      final line = Path()
        ..moveTo(0, y)
        ..cubicTo(
          size.width * 0.37,
          y - 38,
          size.width * 0.6,
          y + 40,
          size.width,
          y - 8,
        );
      canvas.drawPath(line, paint);
    }
  }

  @override
  bool shouldRepaint(_Waves oldDelegate) => false;
}
