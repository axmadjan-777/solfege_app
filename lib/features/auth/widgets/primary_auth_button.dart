import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class PrimaryAuthButton extends StatelessWidget {
  const PrimaryAuthButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final active = !isLoading && onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        gradient: active
            ? const LinearGradient(
                colors: [Color(0xFFC1CDFF), Color(0xFFD3BCFF)],
              )
            : null,
        boxShadow: active
            ? [
                BoxShadow(
                    color: AppColors.primary.withValues(alpha: .16),
                    blurRadius: 22,
                    offset: const Offset(0, 4)),
              ]
            : null,
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.textOnAccent,
          shadowColor: Colors.transparent,
          minimumSize: const Size(double.infinity, 60),
          padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 14),
        ),
        onPressed: isLoading ? null : onPressed,
        child: isLoading
            ? const SizedBox.square(
                dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
            : Row(children: [
                const SizedBox(width: 22),
                Expanded(child: Text(label, textAlign: TextAlign.center)),
                const Icon(Icons.arrow_forward_rounded, size: 22),
              ]),
      ),
    );
  }
}
