import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../class/Announcement.dart';
import '../class/MiyukiUser.dart';
import '../class/Song.dart';
import '../materials/web_theme.dart';
import '../services/image_service.dart';
import '../widgets/ClubCachedImage.dart';
import '../widgets/RubyText.dart';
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

// 對照日文編輯中文時的一句。line 是日文的第幾行；null 表示中文多出來、日文沒有的一句
class _LyricsRow {
  _LyricsRow(this.paragraph, this.line, String text)
      : controller = TextEditingController(text: text);

  final int paragraph;
  final int? line;
  final TextEditingController controller;
  final focus = FocusNode();

  String get text => controller.text;
  set text(String value) => controller.value = TextEditingValue(
      text: value, selection: TextSelection.collapsed(offset: value.length));

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

/// 編輯日／中／英歌詞、中文譯者與假名；儲存成功時回傳 true，並已更新傳入的 [song]。
class LyricsEditPage extends StatefulWidget {
  const LyricsEditPage({super.key, required this.song});

  final Song song;

  @override
  State<LyricsEditPage> createState() => _LyricsEditPageState();
}

class _LyricsEditPageState extends State<LyricsEditPage> {
  static const _labels = ['日文', '中文', '英文', '假名'];
  static const _chineseTab = 1;
  static const _furiganaTab = 3;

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
  late final _translator =
      TextEditingController(text: widget.song.translator ?? '');
  late final _furigana = TextEditingController(
      text: (widget.song.furigana ?? '').replaceAll('%', '\n'));
  int _language = 0;
  bool _busy = false;
  // 中文分頁：日文唯讀、一句一格填中文，格式一定和日文相同；關掉就是整篇編輯
  bool _besideJapanese = true;
  List<_LyricsRow> _rows = [];

  bool get _changed => [
        for (var i = 0; i < _controllers.length; i++)
          _controllers[i].text != _original[i],
        _translator.text != (widget.song.translator ?? ''),
        _stored(_furigana) != (widget.song.furigana ?? ''),
      ].contains(true);

  String _stored(TextEditingController controller) =>
      controller.text.replaceAll('\r', '').trimRight().replaceAll('\n', '%');

  // 依日文的格式排出每一句，填入目前的中文；多出來的中文留在該段最後，不會不見
  void _openRows() {
    final jp = _controllers[0].text.split('\n');
    final paragraphs = <List<int>>[];
    for (final (i, line) in jp.indexed) {
      if (!Song.isLyricsLine(line)) continue;
      if (i == 0 || !Song.isLyricsLine(jp[i - 1])) paragraphs.add([]);
      paragraphs.last.add(i);
    }
    final jpText = jp.join('%');
    final cnText = _stored(_controllers[_chineseTab]);
    final same = Song.sameFormatLines(jpText, cnText);
    final cnParagraphs = [
      for (final p in Song.lyricsParagraphs(cnText)) p.lines,
    ];
    // 段落數不同就不管中文的段落，照順序填
    final rest = cnParagraphs.expand((lines) => lines).toList();
    List<String> take(int count) {
      final taken = rest.take(count).toList();
      rest.removeRange(0, taken.length);
      return taken;
    }

    final old = _rows;
    _rows = [
      for (final (p, lines) in paragraphs.indexed)
        for (final (n, text) in (same != null
                ? [for (final i in lines) same[i]]
                : cnParagraphs.length == paragraphs.length
                    ? cnParagraphs[p]
                    : take(p == paragraphs.length - 1
                        ? rest.length
                        : lines.length))
            .followedBy(List.filled(lines.length, ''))
            .indexed)
          if (n < lines.length || text != '')
            _LyricsRow(p, n < lines.length ? lines[n] : null, text),
    ];
    // 舊的輸入框要等畫面換掉後才能釋放
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final row in old) {
        row.dispose();
      }
    });
  }

  // 把每一句寫回中文全文；空行與 [1]、[2] 標記照日文
  void _syncRows() {
    final jp = _controllers[0].text.split('\n');
    final texts = {for (final row in _rows) row.line: row.text.trim()};
    _controllers[_chineseTab].text = _rows.every((row) => row.text.trim() == '')
        ? ''
        : [
            for (final (i, line) in jp.indexed) ...[
              Song.isLyricsLine(line) ? texts[i]! : line.trim(),
              if (Song.isLyricsLine(line) &&
                  (i + 1 == jp.length || !Song.isLyricsLine(jp[i + 1])))
                for (final row in _rows)
                  if (row.line == null &&
                      row.text.trim() != '' &&
                      row.paragraph ==
                          _rows.firstWhere((r) => r.line == i).paragraph)
                    row.text.trim(),
            ],
          ].join('\n');
  }

  // 從第 index 句插入，後面的往下移到同一段的第一個空格；沒有空格就多出一句
  void _insertRow(int index, int paragraph, String text) {
    for (; index < _rows.length; index++) {
      final row = _rows[index];
      if (row.paragraph != paragraph) break;
      final next = row.text;
      row.text = text;
      if (next.trim() == '') return;
      text = next;
    }
    _rows.insert(index, _LyricsRow(paragraph, null, text));
  }

  // Enter 到下一句（在句子中間就切開），貼上多行就往下分到各句
  void _rowChanged(_LyricsRow row, String value) {
    if (!value.contains('\n')) return _syncRows();
    final lines = value.replaceAll('\r', '').split('\n');
    var focus = row;
    if (row == _rows.first &&
        _rows.skip(1).every((other) => other.text.trim() == '') &&
        lines.where(Song.isLyricsLine).length > 1) {
      // 還沒有其他中文：當成貼上整首
      _controllers[_chineseTab].text = value;
      _openRows();
      focus = _rows.first;
    } else {
      row.text = lines.first;
      var index = _rows.indexOf(row);
      var paragraph = row.paragraph;
      var inserted = false;
      for (final line in lines.skip(1)) {
        if (Song.isLyricsLine(line)) {
          _insertRow(++index, paragraph, line);
          inserted = true;
        } else if (inserted) {
          // 貼上的內容有空行：接著填下一段
          final next = _rows.indexWhere((r) => r.paragraph > paragraph);
          if (next > 0 && _rows[index].paragraph == paragraph) {
            index = next - 1;
            paragraph = _rows[next].paragraph;
          }
        }
      }
      if (!inserted) index++;
      // 在句首按 Enter 是要空出這一句，游標留在這裡
      if (lines.first != '' || !inserted) {
        focus = _rows[index.clamp(0, _rows.length - 1)];
      }
    }
    _syncRows();
    setState(() {});
    WidgetsBinding.instance
        .addPostFrameCallback((_) => focus.focus.requestFocus());
  }

  // 在空格按 Backspace：同一段後面的往上移一句
  KeyEventResult _rowKey(_LyricsRow row, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.backspace ||
        row.text != '') return KeyEventResult.ignored;
    final rows = _rows.where((r) => r.paragraph == row.paragraph).toList();
    final after = rows.sublist(rows.indexOf(row));
    if (after.every((r) => r.text == '')) {
      final index = _rows.indexOf(row);
      if (index > 0) _rows[index - 1].focus.requestFocus();
      return KeyEventResult.handled;
    }
    for (var i = 0; i < after.length; i++) {
      after[i].text = i + 1 < after.length ? after[i + 1].text : '';
    }
    if (after.last.line == null) {
      _rows.remove(after.last);
      WidgetsBinding.instance
          .addPostFrameCallback((_) => after.last.dispose());
    }
    _syncRows();
    setState(() {});
    return KeyEventResult.handled;
  }

  Widget _rowsEditor() {
    final jp = _controllers[0].text.split('\n');
    final error = Theme.of(context).colorScheme.error;
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 600;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, row) in _rows.indexed) ...[
            if (n > 0 && _rows[n - 1].paragraph != row.paragraph)
              const SizedBox(height: 22),
            // 這一段的 [1]、[2] 標記
            if (row.line case final line?
                when line > 0 &&
                    jp[line - 1].trim() != '' &&
                    !Song.isLyricsLine(jp[line - 1]))
              Text(jp[line - 1].trim(),
                  style: const TextStyle(color: yukiWebMuted)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: wide
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    flex: wide ? 1 : 0,
                    fit: wide ? FlexFit.tight : FlexFit.loose,
                    child: Text(
                      row.line == null ? '日文沒有這一句' : jp[row.line!],
                      style: TextStyle(
                          fontSize: 15,
                          color: row.line == null ? error : null),
                    ),
                  ),
                  SizedBox(width: wide ? 16 : 0, height: wide ? 0 : 5),
                  Flexible(
                    flex: wide ? 1 : 0,
                    fit: wide ? FlexFit.tight : FlexFit.loose,
                    child: Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      onKeyEvent: (_, event) => _rowKey(row, event),
                      child: TextField(
                        key: ObjectKey(row),
                        controller: row.controller,
                        focusNode: row.focus,
                        maxLines: null,
                        keyboardType: TextInputType.multiline,
                        style: const TextStyle(fontSize: 15),
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                        onChanged: (value) => _rowChanged(row, value),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    for (final controller in _controllers) {
      controller.dispose();
    }
    _translator.dispose();
    _furigana.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final [jp, cn, en] = [for (final c in _controllers) _stored(c)];
    final saved = await runAdminAction(
        context,
        () => Song.updateLyrics(widget.song,
            jp: jp,
            cn: cn,
            en: en,
            furigana: _stored(_furigana),
            translator: _translator.text.trim()),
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

  Widget _furiganaEditor() {
    final readings = Song.readings(_stored(_furigana));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text(
        '一行一個「詞=讀音」，例如 走る=はしる，只會標在漢字和數字上（20才=はたち）。\n'
        '這裡的讀音整首歌共用。只有某一句唸法不同時，在日文歌詞的那個詞後面用括號寫，'
        '例如 私(あたし)，那一句就會優先用括號裡的讀音。\n'
        '和聲的括號如果接在漢字後面、裡面又只有假名，中間要空一格，例如 愛　(ラララ)，才不會被當成讀音。',
        style: TextStyle(fontSize: 13, color: yukiWebMuted),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _furigana,
        minLines: 6,
        maxLines: null,
        keyboardType: TextInputType.multiline,
        decoration: const InputDecoration(hintText: '詞=讀音'),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 20),
      const Text('預覽', style: TextStyle(fontSize: 13, color: yukiWebMuted)),
      for (final line in _controllers[0].text.split('\n'))
        Align(
          alignment: Alignment.centerLeft,
          child: Builder(
            builder: (context) {
              final (:text, :ruby) = Song.rubyLine(line, readings);
              return RubyText(text,
                  ruby: ruby,
                  style: DefaultTextStyle.of(context)
                      .style
                      .copyWith(fontSize: 15));
            },
          ),
        ),
    ]);
  }

  /// 日文和中文的段落或行數不同、無法一句對一句時的說明
  String? get _alignProblem {
    final jp = Song.lyricsParagraphs(_stored(_controllers[0]));
    final cn = Song.lyricsParagraphs(_stored(_controllers[1]));
    if (jp.isEmpty || cn.isEmpty) return null;
    final same = Song.sameFormatLines(
        _stored(_controllers[0]), _stored(_controllers[1]));
    if (same != null) {
      final missing = jp.fold(0, (sum, p) => sum + p.lines.length) -
          same.where(Song.isLyricsLine).length;
      return missing == 0 ? null : '還有 $missing 句沒有中文。';
    }
    if (jp.length != cn.length) {
      return '日文有 ${jp.length} 段、中文有 ${cn.length} 段，段落數相同才會顯示對照。';
    }
    final different = [
      for (var i = 0; i < jp.length; i++)
        if (jp[i].lines.length != cn[i].lines.length)
          '第 ${i + 1} 段（日文 ${jp[i].lines.length} 行、中文 ${cn[i].lines.length} 行）',
    ];
    return different.isEmpty
        ? null
        : '${different.join('、')}行數不同，對照時會整段放在一起；行數相同才會一句對一句。';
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
                  onSelectionChanged: (value) => setState(() {
                    _language = value.first;
                    if (_language == _chineseTab) _openRows();
                  }),
                ),
                const SizedBox(height: 14),
                if (_language == _chineseTab) ...[
                  TextField(
                    controller: _translator,
                    decoration: const InputDecoration(
                        labelText: '譯者', hintText: '不填就不顯示'),
                  ),
                  const SizedBox(height: 14),
                  if (_rows.isNotEmpty) ...[
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilterChip(
                          label: const Text('對照日文'),
                          selected: _besideJapanese,
                          onSelected: (value) => setState(() {
                            _besideJapanese = value;
                            if (value) _openRows();
                          }),
                        ),
                        if (_besideJapanese)
                          const Text('按 Enter 到下一句。還沒有中文時，整首可以直接貼在第一格。',
                              style:
                                  TextStyle(fontSize: 13, color: yukiWebMuted)),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  // 邊打字邊檢查和日文的行數
                  ListenableBuilder(
                    listenable: _controllers[_chineseTab],
                    builder: (context, _) => _alignProblem == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(_alignProblem!,
                                style: TextStyle(
                                    fontSize: 13,
                                    color:
                                        Theme.of(context).colorScheme.error)),
                          ),
                  ),
                ],
                if (_language == _furiganaTab)
                  _furiganaEditor()
                else if (_language == _chineseTab &&
                    _besideJapanese &&
                    _rows.isNotEmpty)
                  _rowsEditor()
                else
                  TextField(
                    key: ValueKey(_language),
                    controller: _controllers[_language],
                    minLines: 12,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    decoration:
                        const InputDecoration(hintText: '一句一行，段落之間空一行'),
                  ),
              ]),
            ),
          ),
        ),
      );
}
