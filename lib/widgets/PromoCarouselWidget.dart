import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import '../class/Announcement.dart';
import '../materials/InitData.dart';
import '../materials/web_theme.dart';
import '../screens/admin_page.dart';
import 'BoundedNetworkImage.dart';
import 'ClubCachedImage.dart';

class PromoCarouselWidget extends StatefulWidget {
  const PromoCarouselWidget({Key? key}) : super(key: key);

  @override
  State<PromoCarouselWidget> createState() => _PromoCarouselWidgetState();
}

// 圖片比例不一、圖上多半已有文字：圖片一律完整呈現、不裁切也不疊字，說明放在旁邊（窄螢幕在下方），
// 整張卡片用同一張圖的模糊色彩當底，讓不同比例的圖看起來都像同一套
class _PromoCarouselWidgetState extends State<PromoCarouselWidget> {
  // 從很後面的頁數開始，往前往後都能一直滑；1～10 都能整除，第一張一定是最新的
  static const _initialPage = 25200;
  static const _interval = Duration(seconds: 6);
  static const _controlsHeight = 40.0;

  final Stream<List<Announcement>> _announcements = Announcement.watch(
    limit: Announcement.homeLimit,
  );
  final _pageController = PageController(initialPage: _initialPage);
  final _page = ValueNotifier(_initialPage);
  final _backdrops = <String>{};
  Timer? _timer;
  int _count = 0;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 被其他頁蓋住、或系統設定減少動態效果時不輪播
    _visible =
        TickerMode.of(context) && !MediaQuery.disableAnimationsOf(context);
    _restartTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    _page.dispose();
    super.dispose();
  }

  // 每次換頁都重新計時，手動滑過後不會馬上又被換掉
  void _restartTimer() {
    _timer?.cancel();
    if (!_visible || _count <= 1) return;
    _timer = Timer(_interval, () => _goTo(_page.value + 1));
  }

  void _goTo(int page) {
    if (!_pageController.hasClients) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOutCubic,
    );
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _timer?.cancel();
    } else if (notification is ScrollEndNotification) {
      _restartTimer();
    }
    return false;
  }

  // Click URL
  Future<void> _launchUrl(String urlString) async {
    final url = Uri.tryParse(urlString);
    if (urlString.isEmpty || url == null) return;
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      debugPrint('Can not launch URL: $urlString');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = InitData.miyukiUser.isAdmin;
    return StreamBuilder<List<Announcement>>(
      stream: _announcements,
      builder: (context, snapshot) {
        final ads = snapshot.data ?? const <Announcement>[];
        if (_count != ads.length) {
          _count = ads.length;
          _restartTimer();
        }
        final waiting = snapshot.connectionState == ConnectionState.waiting;
        if (ads.isEmpty && !waiting && !isAdmin) return const SizedBox.shrink();

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final sideBySide = width >= 480;
            return Container(
              // 電腦版由首頁決定高度（與留言板底部切齊）
              height: constraints.hasBoundedHeight
                  ? constraints.maxHeight
                  : sideBySide
                      ? 300
                      : width * 0.6 + 140,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: yukiWebSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              foregroundDecoration: BoxDecoration(
                border: Border.all(color: yukiWebBorder),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 先排版所有廣告的文字：網頁遇到新漢字會補下載字型並重排整頁，
                  // 等到換頁才發生的話會卡一下
                  Offstage(
                    child: Text(ads.map((ad) => ad.description).join()),
                  ),
                  if (ads.isNotEmpty) _backdrop(ads),
                  if (waiting)
                    const Center(child: CircularProgressIndicator())
                  else if (ads.length == 1)
                    _slide(ads.first, sideBySide)
                  else if (ads.isNotEmpty)
                    NotificationListener<ScrollNotification>(
                      onNotification: _onScroll,
                      child: PageView.builder(
                        controller: _pageController,
                        // 先備好前後頁，換頁時圖片已載入
                        allowImplicitScrolling: true,
                        onPageChanged: (index) => _page.value = index,
                        itemBuilder: (context, index) => RepaintBoundary(
                          child: _slide(ads[index % ads.length], sideBySide),
                        ),
                      ),
                    ),
                  if (ads.length > 1)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: _controlsHeight,
                      child: _controls(ads.length, arrows: sideBySide),
                    ),
                  if (isAdmin)
                    Positioned(
                      bottom: 0,
                      right: 4,
                      height: _controlsHeight,
                      child: IconButton(
                        tooltip: '編輯廣告',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AdminPage()),
                        ),
                        icon: const Icon(Icons.edit, size: 18),
                        color: Colors.white70,
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _slide(Announcement ad, bool sideBySide) {
    final hasLink = ad.clickUrl.isNotEmpty;
    final hasText = ad.description.trim().isNotEmpty;
    final artwork = _artwork(ad);
    return MouseRegion(
      cursor: hasLink ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _launchUrl(ad.clickUrl),
        child: Padding(
          padding: sideBySide
              ? const EdgeInsets.fromLTRB(24, 24, 24, _controlsHeight)
              : const EdgeInsets.fromLTRB(16, 16, 16, _controlsHeight),
          child: !hasText
              ? Center(child: artwork)
              : sideBySide
                  ? LayoutBuilder(
                      builder: (context, constraints) => Row(
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth * 0.52,
                            ),
                            child: artwork,
                          ),
                          const SizedBox(width: 24),
                          Expanded(child: _caption(ad, sideBySide)),
                        ],
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: Center(child: artwork)),
                        const SizedBox(height: 14),
                        _caption(ad, sideBySide),
                      ],
                    ),
        ),
      ),
    );
  }

  // 極小縮圖放大就是柔和的色彩底，不必即時運算模糊；換頁時淡入淡出。
  // 前後張先載入，載過的都留著（一張不到 1KB），淡入時圖片一定已備好
  Widget _backdrop(List<Announcement> ads) => RepaintBoundary(
        child: ValueListenableBuilder<int>(
          valueListenable: _page,
          builder: (context, page, _) {
            final current = page % ads.length;
            for (final i in [page - 1, page, page + 1]) {
              _backdrops.add(ads[i % ads.length].imageUrl);
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                for (var i = 0; i < ads.length; i++)
                  if (ads[i].imageUrl.isNotEmpty &&
                      _backdrops.contains(ads[i].imageUrl))
                    _fade(
                      key: ValueKey(i),
                      visible: i == current,
                      child: Image(
                        image: BoundedNetworkImage(ads[i].imageUrl, 12),
                        fit: BoxFit.cover,
                        color: const Color(0xb8141620),
                        colorBlendMode: BlendMode.srcATop,
                        filterQuality: FilterQuality.high,
                        // 還沒載好就被跳到時，載好後淡入而不是突然出現
                        frameBuilder: (_, child, frame, synchronous) =>
                            synchronous
                                ? child
                                : _fade(visible: frame != null, child: child),
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
              ],
            );
          },
        ),
      );

  Widget _fade({Key? key, required bool visible, required Widget child}) =>
      AnimatedOpacity(
        key: key,
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 500),
        child: child,
      );

  // 圖片依原本比例縮放；不加陰影，帶透明邊的圖才不會多出一塊暗色方框
  Widget _artwork(Announcement ad) {
    const fallback = Image(
      image: AssetImage('assets/images/login_icon_cover.jpg'),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: ad.imageUrl.isEmpty
          ? fallback
          : ClubCachedImage(
              url: ad.imageUrl,
              fit: BoxFit.contain,
              errorWidget: fallback,
            ),
    );
  }

  // 第一行是標題，其餘當副標
  Widget _caption(Announcement ad, bool sideBySide) {
    final lines = ad.description.trim().split('\n');
    final subtitle = lines.skip(1).join('\n').trim();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lines.first,
          maxLines: sideBySide ? 4 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white,
            fontSize: sideBySide ? 18 : 16,
            height: 1.45,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            maxLines: sideBySide ? 3 : 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ],
        // 直向空間小，有副標時就不再放連結文字（整張卡片都能點）
        if (ad.clickUrl.isNotEmpty && (sideBySide || subtitle.isEmpty)) ...[
          SizedBox(height: sideBySide ? 14 : 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppLocalizations.of(context)!.view_details,
                style: const TextStyle(
                  color: yukiWebAccent,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Icon(Icons.chevron_right, color: yukiWebAccent, size: 18),
            ],
          ),
        ],
      ],
    );
  }

  // 目前第幾張；點圓點直接跳過去，寬螢幕兩側加上前後按鈕
  Widget _controls(int count, {required bool arrows}) =>
      ValueListenableBuilder<int>(
        valueListenable: _page,
        builder: (context, page, _) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (arrows) _arrow(Icons.chevron_left, page - 1),
            for (var i = 0; i < count; i++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _goTo(page - page % count + i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 14,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: i == page % count ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == page % count ? Colors.white : Colors.white30,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            if (arrows) _arrow(Icons.chevron_right, page + 1),
          ],
        ),
      );

  Widget _arrow(IconData icon, int page) => IconButton(
        onPressed: () => _goTo(page),
        icon: Icon(icon, size: 20),
        color: Colors.white70,
        visualDensity: VisualDensity.compact,
      );
}
