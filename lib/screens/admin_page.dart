import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../class/Announcement.dart';
import '../class/MiyukiUser.dart';
import '../class/Song.dart';
import '../materials/web_theme.dart';
import '../services/image_service.dart';
import '../widgets/ClubCachedImage.dart';
import '../widgets/web_page_shell.dart';

// 管理員專用（帳號帶有 Firebase Auth 自訂權限 admin: true）。
// 這裡只決定按鈕顯不顯示，真正的權限由 Firestore／Storage 規則把關。

/// 執行寫入並用 SnackBar 告知結果；成功時回傳 true。
Future<bool> runAdminAction(
    BuildContext context, Future<void> Function() action,
    {required String done}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    messenger.showSnackBar(SnackBar(content: Text(done)));
    return true;
  } catch (error) {
    debugPrint('Admin action failed: $error');
    messenger
        .showSnackBar(const SnackBar(content: Text('沒有成功，請確認網路與管理員權限後再試一次')));
    return false;
  }
}

/// 刪除前先確認。
Future<void> confirmAdminDelete(BuildContext context, String message,
    Future<void> Function() action) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('確定要刪除嗎？'),
      content: Text(message, maxLines: 6, overflow: TextOverflow.ellipsis),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消')),
        TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('刪除', style: TextStyle(color: Colors.red))),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await runAdminAction(context, action, done: '已刪除');
}

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _announcements = Announcement.watch();
  final _email = TextEditingController();
  MiyukiUser? _member;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _edit([Announcement? ad]) => showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => _AnnouncementDialog(ad: ad),
      );

  Future<void> _findMember() async {
    final email = _email.text.trim().toLowerCase();
    if (email.isEmpty || _busy) return;
    setState(() => _busy = true);
    MiyukiUser? member;
    var message = '找不到這個會員，對方要先登入過一次網站';
    try {
      member = await MiyukiUser.findMember(email);
    } catch (error) {
      debugPrint('Member lookup failed: $error');
      message = '查詢失敗，請確認網路與管理員權限';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _member = member;
    });
    if (member == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _setVip(bool vip) async {
    final member = _member!;
    setState(() => _busy = true);
    final saved = await runAdminAction(
        context, () => MiyukiUser.setVip(member.email!, vip),
        done: vip ? '已設為 VIP，對方重新載入網頁後生效' : '已取消 VIP，對方重新載入網頁後生效');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved) member.vip = vip;
    });
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleLarge;
    return Scaffold(
      appBar: AppBar(title: const Text('管理')),
      body: WebPageShell(
        maxWidth: 760,
        child: ListView(children: [
          Row(children: [
            Expanded(child: Text('首頁廣告', style: titleStyle)),
            FilledButton.icon(
              onPressed: _edit,
              icon: const Icon(Icons.add),
              label: const Text('新增'),
            ),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 4, bottom: 12),
            child: Text('越上面越先顯示，首頁最多顯示前 ${Announcement.homeLimit} 則',
                style: TextStyle(color: yukiWebMuted)),
          ),
          StreamBuilder<List<Announcement>>(
            stream: _announcements,
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('廣告載入失敗');
              final ads = snapshot.data;
              if (ads == null) {
                return const Center(child: CircularProgressIndicator());
              }
              if (ads.isEmpty) return const Text('目前沒有廣告');
              return Column(children: [
                for (var i = 0; i < ads.length; i++) _adRow(ads, i),
              ]);
            },
          ),
          const SizedBox(height: 28),
          Text('會員 VIP', style: titleStyle),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(hintText: '會員的 email'),
                onSubmitted: (_) => _findMember(),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
                onPressed: _busy ? null : _findMember, child: const Text('查詢')),
          ]),
          if (_member != null)
            SwitchListTile(
              title: Text(_member!.name ?? ''),
              subtitle: Text(_member!.email ?? ''),
              value: _member!.vip == true,
              onChanged: _busy ? null : _setVip,
            ),
          const SizedBox(height: 40),
        ]),
      ),
    );
  }

  Widget _adRow(List<Announcement> ads, int index) {
    final ad = ads[index];
    void swapWith(int other) =>
        runAdminAction(context, () => Announcement.swap(ad, ads[other]),
            done: '已調整順序');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _edit(ad),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            SizedBox(
              width: 92,
              height: 60,
              child: ad.imageUrl.isEmpty
                  ? const Icon(Icons.image_not_supported_outlined)
                  : ClubCachedImage(
                      url: ad.imageUrl,
                      fit: BoxFit.cover,
                      errorWidget: const Icon(Icons.broken_image_outlined)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ad.description.isEmpty ? '（沒有文字）' : ad.description,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (ad.clickUrl.isNotEmpty)
                    Text(ad.clickUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(color: yukiWebMuted, fontSize: 12)),
                ],
              ),
            ),
            Column(children: [
              _smallButton('往前', Icons.keyboard_arrow_up,
                  index == 0 ? null : () => swapWith(index - 1)),
              _smallButton('往後', Icons.keyboard_arrow_down,
                  index == ads.length - 1 ? null : () => swapWith(index + 1)),
            ]),
            _smallButton(
              '刪除',
              Icons.delete_outline,
              () => confirmAdminDelete(
                  context,
                  ad.description.isEmpty ? '這則廣告會從首頁移除。' : ad.description,
                  () => Announcement.delete(ad.id)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _smallButton(String tip, IconData icon, VoidCallback? onPressed) =>
      IconButton(
        tooltip: tip,
        onPressed: onPressed,
        icon: Icon(icon),
        visualDensity: VisualDensity.compact,
      );
}

class _AnnouncementDialog extends StatefulWidget {
  const _AnnouncementDialog({this.ad});

  final Announcement? ad;

  @override
  State<_AnnouncementDialog> createState() => _AnnouncementDialogState();
}

class _AnnouncementDialogState extends State<_AnnouncementDialog> {
  late final _description = TextEditingController(text: widget.ad?.description);
  late final _clickUrl = TextEditingController(text: widget.ad?.clickUrl);
  late String _imageUrl = widget.ad?.imageUrl ?? '';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    _clickUrl.dispose();
    super.dispose();
  }

  Future<void> _run(String error, Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      debugPrint('Announcement edit failed: $e');
      _error = error;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 85);
    if (file == null || !mounted) return;
    await _run('圖片上傳失敗，請再試一次', () async {
      _imageUrl = await ImageService.uploadAnnouncementImage(file);
    });
  }

  Future<void> _save() async {
    final link = _clickUrl.text.trim();
    final uri = Uri.tryParse(link);
    if (_imageUrl.isEmpty) {
      setState(() => _error = '請先選一張圖片');
      return;
    }
    if (link.isNotEmpty &&
        (uri == null ||
            !(uri.isScheme('https') || uri.isScheme('http')) ||
            uri.host.isEmpty)) {
      setState(() => _error = '連結要以 https:// 開頭');
      return;
    }
    await _run('儲存失敗，請確認網路與管理員權限', () async {
      await Announcement.save(
        id: widget.ad?.id,
        description: _description.text.trim(),
        imageUrl: _imageUrl,
        clickUrl: link,
      );
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.ad == null ? '新增廣告' : '編輯廣告'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_imageUrl.isNotEmpty)
                SizedBox(
                  height: 180,
                  child: ClubCachedImage(url: _imageUrl, fit: BoxFit.contain),
                ),
              TextButton.icon(
                onPressed: _busy ? null : _pickImage,
                icon: const Icon(Icons.image_outlined),
                label: Text(_imageUrl.isEmpty ? '選擇圖片' : '更換圖片'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _description,
                minLines: 1,
                maxLines: null,
                decoration: const InputDecoration(labelText: '文字（可不填，最多顯示兩行）'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _clickUrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(labelText: '點擊後開啟的連結（可不填）'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: const Text('取消')),
          TextButton(onPressed: _busy ? null : _save, child: const Text('儲存')),
        ],
      );
}

/// 編輯日／中／英歌詞；儲存成功時回傳 true，並已更新傳入的 [song]。
class LyricsEditPage extends StatefulWidget {
  const LyricsEditPage({super.key, required this.song});

  final Song song;

  @override
  State<LyricsEditPage> createState() => _LyricsEditPageState();
}

class _LyricsEditPageState extends State<LyricsEditPage> {
  static const _labels = ['日文', '中文', '英文'];

  // 資料庫以 % 分行，編輯時換成一般換行
  late final _controllers = [
    for (final text in [
      widget.song.lyrics_jp,
      widget.song.lyrics_cn,
      widget.song.lyrics_en,
    ])
      TextEditingController(text: (text ?? '').replaceAll('%', '\n')),
  ];
  late final _original = [for (final c in _controllers) c.text];
  int _language = 0;
  bool _busy = false;

  bool get _changed => [
        for (var i = 0; i < _controllers.length; i++)
          _controllers[i].text != _original[i]
      ].contains(true);

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final [jp, cn, en] = [
      for (final c in _controllers)
        c.text.replaceAll('\r', '').trimRight().replaceAll('\n', '%'),
    ];
    final saved = await runAdminAction(
        context, () => Song.updateLyrics(widget.song, jp: jp, cn: cn, en: en),
        done: '歌詞已儲存');
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, true);
    } else {
      setState(() => _busy = false);
    }
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('放棄修改嗎？'),
        content: const Text('歌詞還沒儲存。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('繼續編輯')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('放棄')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || _busy) return;
          _changed ? _confirmLeave() : Navigator.pop(context);
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text('編輯歌詞：${widget.song.name.replaceAll('_', ' ')}'),
            actions: [
              TextButton(
                  onPressed: _busy ? null : _save, child: const Text('儲存')),
              const SizedBox(width: 8),
            ],
          ),
          body: WebPageShell(
            maxWidth: 760,
            // 整頁捲動、輸入框不限行數（原因見歌曲頁留言視窗的註解）
            child: SingleChildScrollView(
              child: Column(children: [
                SegmentedButton<int>(
                  segments: [
                    for (var i = 0; i < _labels.length; i++)
                      ButtonSegment(value: i, label: Text(_labels[i])),
                  ],
                  selected: {_language},
                  onSelectionChanged: (value) =>
                      setState(() => _language = value.first),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: ValueKey(_language),
                  controller: _controllers[_language],
                  minLines: 12,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  decoration: const InputDecoration(hintText: '一句一行，段落之間空一行'),
                ),
              ]),
            ),
          ),
        ),
      );
}
