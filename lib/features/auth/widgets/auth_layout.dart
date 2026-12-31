import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';

/// Keep the native interactive back gesture on Apple devices.
Route<void> authRoute(BuildContext context, WidgetBuilder builder) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  if (!kIsWeb && !reduced && Theme.of(context).platform == TargetPlatform.iOS) {
    return MaterialPageRoute<void>(builder: builder);
  }
  return PageRouteBuilder<void>(
    pageBuilder: (context, _, __) => builder(context),
    transitionDuration:
        reduced ? Duration.zero : const Duration(milliseconds: 420),
    reverseTransitionDuration:
        reduced ? Duration.zero : const Duration(milliseconds: 300),
    transitionsBuilder: (context, animation, _, child) {
      final ease = animation.drive(CurveTween(curve: Curves.easeInOutCubic));
      return FadeTransition(opacity: ease, child: child);
    },
  );
}

/// Fit the available height when possible. The whole page can scroll when
/// text is enlarged or the software keyboard leaves less room.
class AuthViewport extends StatelessWidget {
  const AuthViewport({super.key, required this.builder});

  final Widget Function(BuildContext, Size) builder;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: LayoutBuilder(
                builder: (context, bounds) => SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: bounds.maxHeight),
                    child: builder(context, bounds.biggest),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class AuthWave extends StatelessWidget {
  const AuthWave(
      {super.key,
      required this.height,
      this.open = false,
      this.success = false,
      this.icon,
      this.showLogo = false,
      this.intensity = 1});

  final bool showLogo;

  final double height;
  final bool open;
  final bool success;
  final IconData? icon;
  final double intensity;

  @override
  Widget build(BuildContext context) {
    final diameter = (height * .52).clamp(34.0, 90.0);
    final field = WaveField(
      height: height,
      intensity: intensity,
      open: open,
      success: success,
      child: icon == null && !showLogo
          ? null
          : Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: success
                      ? const [Color(0xFF336068), Color(0xFF142F35)]
                      : const [Color(0xFF615A93), Color(0xFF261F45)],
                ),
                border: Border.all(
                    color: AppColors.textPrimary.withValues(alpha: .64)),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.primary.withValues(alpha: .16),
                      spreadRadius: 6,
                      blurRadius: 1),
                ],
              ),
              child: showLogo
                  ? ClipOval(
                      child: Image.asset("assets/app_icon.png",
                          excludeFromSemantics: true, fit: BoxFit.cover))
                  : Icon(icon,
                      size: diameter * .55,
                      color:
                          success ? AppColors.success : AppColors.textPrimary),
            ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return field;
    return Hero(
      tag: 'auth-wave',
      child: field,
    );
  }
}

class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key, required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onPressed,
        tooltip: 'Назад',
        style: IconButton.styleFrom(
          minimumSize: const Size.square(44),
          side: const BorderSide(color: AppColors.border),
          backgroundColor: AppColors.surface,
        ),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
      );
}

/// Common structure for sign-in, registration, recovery and email confirmation.
class AuthLayout extends StatelessWidget {
  const AuthLayout(
      {super.key,
      required this.title,
      required this.subtitle,
      this.icon,
      this.content,
      this.error,
      required this.action,
      this.secondary,
      this.success = false});

  final String title;
  final String subtitle;
  final IconData? icon;
  final Widget? content;
  final String? error;
  final Widget action;
  final Widget? secondary;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AuthViewport(builder: (context, size) {
      final compact = size.height < 670;
      final waveHeight = (size.height - 535).clamp(0.0, 230.0);
      return Padding(
        padding:
            EdgeInsets.only(top: compact ? 4 : 16, bottom: compact ? 8 : 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Row(children: [
                    SizedBox(
                        width: 48,
                        child: Navigator.canPop(context)
                            ? AuthBackButton(
                                onPressed: () =>
                                    Navigator.of(context).maybePop())
                            : null),
                    Expanded(
                      child: Text('Сольфеджио',
                          textAlign: TextAlign.center,
                          style: theme.titleMedium),
                    ),
                    const SizedBox(width: 48, height: 48),
                  ]),
                ),
                if (waveHeight >= 55)
                  AuthWave(
                      height: waveHeight,
                      open: true,
                      success: success,
                      showLogo: icon == null,
                      icon: icon),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(
                    children: [
                      Text(title,
                          textAlign: TextAlign.center,
                          style: theme.headlineSmall?.copyWith(
                            fontSize: compact || size.width < 370 ? 26 : 31,
                            letterSpacing: -.9,
                          )),
                      const SizedBox(height: 8),
                      Text(subtitle,
                          textAlign: TextAlign.center,
                          style: theme.bodyLarge?.copyWith(
                            fontSize: 15,
                            color: AppColors.textSecondary,
                          )),
                      if (content != null) ...[
                        SizedBox(height: compact ? 16 : 28),
                        content!,
                      ],
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(22, compact ? 12 : 24, 22, 0),
              child: Column(children: [
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                        liveRegion: true,
                        child: Text(error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.error))),
                  ),
                action,
                if (secondary != null) ...[
                  const SizedBox(height: 6),
                  secondary!,
                ],
              ]),
            ),
          ],
        ),
      );
    });
  }
}
