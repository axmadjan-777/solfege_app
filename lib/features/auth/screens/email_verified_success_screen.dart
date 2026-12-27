import 'package:flutter/material.dart';

import '../widgets/auth_layout.dart';
import '../widgets/primary_auth_button.dart';

class EmailVerifiedSuccessScreen extends StatelessWidget {
  const EmailVerifiedSuccessScreen({
    super.key,
    required this.onStart,
  });

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Email подтверждён',
      subtitle: 'Аккаунт готов. Можно начинать заниматься сольфеджио.',
      icon: Icons.check_rounded,
      success: true,
      action: PrimaryAuthButton(label: 'Старт', onPressed: onStart),
    );
  }
}
