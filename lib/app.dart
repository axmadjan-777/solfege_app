import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/wave_field.dart';
import 'features/auth/screens/auth_gate.dart';
import 'features/coach/coach_controller.dart';
import 'features/coach/coach_layer.dart';

class SolfegeApp extends StatefulWidget {
  const SolfegeApp({super.key, this.coach});

  final CoachController? coach;

  @override
  State<SolfegeApp> createState() => _SolfegeAppState();
}

class _SolfegeAppState extends State<SolfegeApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final CoachController _coach = widget.coach ?? CoachController();

  @override
  void dispose() {
    if (widget.coach == null) _coach.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CoachScope(
      controller: _coach,
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'Сольфеджио',
        theme: AppTheme.wave,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => AppViewport(
          child: WaveMotion(
            child: CoachOverlay(
              navigatorKey: _navigatorKey,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
        home: const AuthGate(),
      ),
    );
  }
}

/// Constrain the whole navigator, including route overlays and coach targets.
/// The widget hierarchy stays the same when rotating or resizing a window.
class AppViewport extends StatelessWidget {
  const AppViewport({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width.clamp(0.0, 640.0);
    return ColoredBox(
      color: const Color(0xFF101124),
      child: Center(
          child: SizedBox(
              width: width,
              child: MediaQuery(
                data: media.copyWith(size: Size(width, media.size.height)),
                child: child,
              ))),
    );
  }
}
