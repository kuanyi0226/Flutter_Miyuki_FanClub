import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';

/// 網頁最下方的版權與非官方聲明
class SiteFooter extends StatelessWidget {
  const SiteFooter({super.key});

  static const _email = 'miyukisamafansclub@gmail.com';
  static const _line = Color(0xff2a2e3b);
  static const _accent = Color(0xffe5bde3);
  static const _muted = Color(0xff8d93a5);
  static const _style = TextStyle(color: _muted, fontSize: 12, height: 1.7);

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final about = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text.rich(
          TextSpan(
            text: 'YUKI CLUB',
            style: TextStyle(
              color: _accent,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
            children: [
              TextSpan(
                text: '   Since 2023',
                style: TextStyle(
                  color: _muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(strings.footer_unofficial, style: _style),
        InkWell(
          onTap: () => launchUrl(Uri(scheme: 'mailto', path: _email)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _email,
              style: _style.copyWith(color: _accent.withValues(alpha: .8)),
            ),
          ),
        ),
      ],
    );
    final rights = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.footer_rights, style: _style),
        const Text(
          'Copyright © Yamaha Music Entertainment Holdings, Inc. All rights reserved.',
          style: _style,
        ),
        const SizedBox(height: 8),
        Text(
          '${strings.footer_site} ©\u00A02023–${DateTime.now().year}\u00A0Yuki\u00A0Club',
          style: _style,
        ),
      ],
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _line)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 24),
        child: LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth >= 720
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: about),
                    const SizedBox(width: 48),
                    Expanded(flex: 6, child: rights),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [about, const SizedBox(height: 10), rights],
                ),
        ),
      ),
    );
  }
}

/// 放在捲動頁最後；內容不滿一頁時排到第一個畫面之外，不影響原本的版面
class SliverSiteFooter extends StatelessWidget {
  const SliverSiteFooter({super.key});

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
        builder: (context, constraints) => SliverPadding(
          padding: EdgeInsets.only(
            top: math.max(
              32,
              constraints.viewportMainAxisExtent -
                  constraints.precedingScrollExtent,
            ),
          ),
          sliver: const SliverToBoxAdapter(child: SiteFooter()),
        ),
      );
}
