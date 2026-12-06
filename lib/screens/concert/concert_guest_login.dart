import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';

import '../../navigation/web_paths.dart';

class ConcertGuestLogin extends StatelessWidget {
  const ConcertGuestLogin({super.key});

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context)!.login;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Center(
        child: TextButton.icon(
          key: const ValueKey('concert-guest-login'),
          onPressed: () =>
              context.go(WebPaths.loginFor(GoRouterState.of(context).uri)),
          icon: const Icon(Icons.account_circle_outlined),
          label: Text(label),
        ),
      ),
    );
  }
}
