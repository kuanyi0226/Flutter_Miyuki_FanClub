import 'dart:async';

import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../navigation/web_paths.dart';
import 'package:flutter/services.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:project5_miyuki/class/ChatMessage.dart';
import 'package:project5_miyuki/class/Song.dart';
import 'package:project5_miyuki/materials/InitData.dart';
import 'package:project5_miyuki/screens/song_page.dart';
import 'package:project5_miyuki/services/firebase/chatroom_service.dart';
import 'package:provider/provider.dart';
import '../materials/colors.dart';
import '../materials/web_theme.dart';
import '../widgets/web_page_shell.dart';
import '../widgets/ClubCachedImage.dart';
import '../services/string_service.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import 'admin_page.dart';

class PublicChatRoomPage extends StatefulWidget {
  const PublicChatRoomPage({Key? key}) : super(key: key);

  @override
  State<PublicChatRoomPage> createState() => _PublicChatRoomPage();
}

class _PublicChatRoomPage extends State<PublicChatRoomPage>
    with WidgetsBindingObserver {
  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  /// ChatroomService 只回傳錯誤代碼，這裡轉成目前語言的提示。
  String _yukiError(Object error, String fallback) {
    if (error is! FormatException) return fallback;
    return switch (error.message) {
      'VIP_REQUIRED' => _l10n.yuki_need_vip,
      'SITE_DAILY_LIMIT' => _l10n.yuki_site_limit,
      'USER_DAILY_LIMIT' => _l10n.yuki_user_limit,
      'TOO_FAST' => _l10n.yuki_too_fast,
      'COIN_CONFIRM' => _l10n.yuki_coin_confirm,
      'NO_COIN' => _l10n.yuki_no_coin,
      _ => fallback,
    };
  }

  GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  final _text_controller1 = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _chosenSong = '';
  bool _isBottom = true;
  int _messageLimit = 20;
  final _composerFocus = FocusNode();
  bool _showYukiOption = false;
  bool _askMode = false;
  bool _writingQuestion = false;
  bool _waitingForYuki = false;
  bool _checkingQuota = false;

  bool get _canAskYuki =>
      kIsWeb &&
      ChatroomService.askYukiUrl.isNotEmpty &&
      InitData.miyukiUser.vip == true;

  bool isCountdownActive = false;
  int countdownSeconds = 10;
  Timer? countdownTimer;

  late Stream<List<ChatMessage>> _firebaseStream;

  @override
  void initState() {
    super.initState();
    _loadStream();
    // 監聽整個輸入值（含組字狀態）：組字確定時文字不變、onChanged 不會觸發。
    _text_controller1.addListener(_onComposerChanged);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _text_controller1.dispose();
    _composerFocus.dispose();
    countdownTimer?.cancel();
    super.dispose();
  }

  // 點輸入框時（含關掉鍵盤後再打開）捲到最新訊息，讓輸入框和最後幾則訊息都留在鍵盤上方。
  void _keepComposerVisible() {
    Future.delayed(const Duration(milliseconds: 350), () {
      if (!mounted || !_scrollController.hasClients) return;
      if (_scrollController.offset < 200) {
        _scrollController.animateTo(0,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  void _onComposerChanged() {
    final text = _text_controller1.text;
    // 輸入法還在組字（例如日文鍵盤的「@」）時不跳選項：此時改寫文字會讓輸入法與輸入框不同步而打不出字。
    final show = _canAskYuki &&
        !_askMode &&
        !_text_controller1.value.composing.isValid &&
        RegExp(r'(?:^|\s)[@＠](?:[yｙ](?:[uｕ](?:[kｋ](?:[iｉ])?)?)?)?$', caseSensitive: false)
            .hasMatch(text);
    if (show != _showYukiOption) setState(() => _showYukiOption = show);
  }

  void _selectYuki() {
    if (_text_controller1.value.composing.isValid) return;
    final draft = _text_controller1.text
        .replaceFirst(RegExp(r'[@＠][a-zａ-ｚ]*$', caseSensitive: false), '')
        .trimRight();
    _text_controller1.value = TextEditingValue(
      text: draft,
      selection: TextSelection.collapsed(offset: draft.length),
    );
    setState(() {
      _showYukiOption = false;
      _askMode = true;
    });
    _composerFocus.requestFocus();
  }

  /// 回傳 null 表示不送出；true 表示使用者已同意花 1 枚 Yuki Coin。
  Future<bool?> _checkYukiQuota() async {
    final YukiQuota quota;
    setState(() => _checkingQuota = true);
    try {
      quota = await ChatroomService().fetchYukiQuota();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_yukiError(error, _l10n.yuki_quota_failed)),
        ));
      }
      return null;
    } finally {
      if (mounted) setState(() => _checkingQuota = false);
    }
    if (!mounted) return null;
    String? notice;
    if (quota.siteFull) {
      notice = _l10n.yuki_site_limit;
    } else if (quota.userFull) {
      notice = _l10n.yuki_user_limit;
    } else if (quota.needsCoin && quota.coin < 1) {
      notice = _l10n.yuki_no_coin;
    }
    if (notice != null) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_l10n.yuki_limit_title),
          content: Text(notice!),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(_l10n.yuki_ok),
            ),
          ],
        ),
      );
      return null;
    }
    if (!quota.needsCoin) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l10n.yuki_spend_title),
        content: Text(_l10n.yuki_spend_body(
            quota.free, quota.coin, quota.userLimit - quota.used)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_l10n.yuki_spend_send),
          ),
        ],
      ),
    );
    return confirmed == true ? true : null;
  }

  Future<void> _waitForYuki(
    ChatroomService room,
    String messageId,
    String question,
    bool confirmCoin,
  ) async {
    try {
      await room.askYuki(messageId, question, confirmCoin: confirmCoin);
    } catch (error) {
      // 額度、權限等明確的錯誤直接顯示。其餘（連線中斷、逾時、伺服器錯誤）時
      // Worker 可能已經或仍會寫入回答，先等聊天室出現回答，沒有才顯示無法回覆。
      if (error is! FormatException &&
          await room.waitForYukiReply(messageId,
              timeout: error is StateError
                  ? const Duration(seconds: 10)
                  : const Duration(minutes: 2))) {
        return;
      }
      if (!mounted) return;
      final message = _yukiError(error, _l10n.yuki_no_reply);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _waitingForYuki = false);
    }
  }

  void _loadStream() {
    _firebaseStream = ChatroomService().readMessages(_messageLimit);
  }

  void _loadMoreMessages() {
    setState(() {
      _messageLimit += 20;
      _loadStream();
    });
  }

  void _startCountdown() {
    setState(() {
      isCountdownActive = true;
      countdownSeconds = 10;
    });

    countdownTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      setState(() {
        countdownSeconds--;
      });

      if (countdownSeconds == 0) {
        timer.cancel();
        setState(() {
          isCountdownActive = false;
        });
      }
    });
  }

  //sent message by add button
  Future<void> _sentMessage() async {
    //check cool-down
    if (isCountdownActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please wait $countdownSeconds seconds.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    //message handling
    String snackBarString = '';
    if (kIsWeb ||
        Provider.of<InternetConnectionStatus>(context, listen: false) ==
            InternetConnectionStatus.connected) {
      try {
        //send message
        if (_askMode && !_canAskYuki) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_l10n.yuki_unavailable),
            ),
          );
          return;
        }
        final asking = _askMode;
        if (_writingQuestion || (asking && _waitingForYuki)) return;
        final draft = _text_controller1.text;
        final question = draft.trim();
        if (asking && question.isEmpty) return;
        // 按下傳送就立即清空輸入框；取消、超過上限或送出失敗時再放回。
        _text_controller1.clear();
        if (asking || _showYukiOption) {
          setState(() {
            _showYukiOption = false;
            if (asking) {
              _writingQuestion = true;
              _askMode = false;
            }
          });
        }
        void restoreDraft() {
          if (!mounted) return;
          if (_text_controller1.text.isEmpty) _text_controller1.text = draft;
          if (asking) {
            setState(() {
              _askMode = true;
              _waitingForYuki = false;
            });
          }
        }

        final room = ChatroomService();
        var confirmCoin = false;
        final String messageId;
        try {
          // 提問前先查今日額度：超過上限就提示，需要花 Yuki Coin 時先確認。
          if (asking) {
            final allowed = await _checkYukiQuota();
            if (allowed == null) {
              restoreDraft();
              return;
            }
            confirmCoin = allowed;
            // 確定要送出（含同意花費 Yuki Coin）後才顯示「查詢中」。
            if (mounted) setState(() => _waitingForYuki = true);
          }
          messageId = await room.createMessage(
            text: asking ? '@Yuki $question' : draft,
            senderImgUrl: (InitData.miyukiUser.imgUrl != null)
                ? InitData.miyukiUser.imgUrl!
                : '',
            senderName: (InitData.miyukiUser.vip == false)
                ? InitData.miyukiUser.name!
                : '❆ ${InitData.miyukiUser.name}',
          );
        } catch (_) {
          restoreDraft();
          rethrow;
        }
        if (!mounted) {
          if (asking) {
            unawaited(_waitForYuki(room, messageId, question, confirmCoin));
          }
          return;
        }
        if (asking) {
          unawaited(_waitForYuki(room, messageId, question, confirmCoin));
        }

        if (!kIsWeb) FocusScope.of(context).unfocus();
        _startCountdown();

        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      } catch (e) {
        if (mounted && _writingQuestion) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_l10n.yuki_not_sent)),
          );
        }
        print(e.toString());
      } finally {
        if (mounted && _writingQuestion) {
          setState(() => _writingQuestion = false);
        }
      }
    } else {
      snackBarString = AppLocalizations.of(context)!.no_wifi;
      var snackBar = SnackBar(content: Text(snackBarString));
      ScaffoldMessenger.of(context).showSnackBar(snackBar);
    }
  }

  void _shareSong() {
    _chosenSong = '100人目の恋人';
    String snackBarString = '';
    //dialog
    showDialog(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(
                AppLocalizations.of(context)!.share_song,
                style: TextStyle(color: theme_purple, fontSize: 20),
              ),
              content: Text(AppLocalizations.of(context)!.choose_song),
              actions: [
                Container(
                  padding: EdgeInsets.only(left: 17),
                  child: DropdownSearch<String>(
                    popupProps: PopupProps.dialog(
                      showSearchBox: true,
                    ),
                    items: InitData.allSongs,
                    dropdownDecoratorProps: DropDownDecoratorProps(
                      dropdownSearchDecoration: InputDecoration(
                          labelText: AppLocalizations.of(context)!.song_name),
                    ),
                    selectedItem: _chosenSong,
                    onChanged: (songName) => setState(() {
                      _chosenSong = songName!;
                      //print('choose a song: ' + _chosenSong);
                    }),
                  ),
                ),
                SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    //Share Button
                    TextButton(
                        onPressed: () async {
                          //check cool-down
                          if (isCountdownActive) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'Please wait $countdownSeconds seconds.'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                            return;
                          }
                          if (_chosenSong.isNotEmpty && _chosenSong != '') {
                            if (kIsWeb ||
                                Provider.of<InternetConnectionStatus>(context,
                                        listen: false) ==
                                    InternetConnectionStatus.connected) {
                              await ChatroomService().createMessage(
                                text: '###song_name###' + _chosenSong,
                                senderImgUrl:
                                    (InitData.miyukiUser.imgUrl != null)
                                        ? InitData.miyukiUser.imgUrl!
                                        : '',
                                senderName: (InitData.miyukiUser.vip == false)
                                    ? InitData.miyukiUser.name!
                                    : '❆ ${InitData.miyukiUser.name}',
                              );
                              _startCountdown();

                              if (_scrollController.hasClients) {
                                _scrollController.animateTo(
                                  0.0,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeOut,
                                );
                              }
                            } else {
                              snackBarString =
                                  AppLocalizations.of(context)!.no_wifi;
                              var snackBar =
                                  SnackBar(content: Text(snackBarString));
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(snackBar);
                            }
                          }
                          Navigator.of(context).pop();
                        },
                        child: Text(
                          AppLocalizations.of(context)!.share,
                          style: TextStyle(color: theme_purple, fontSize: 18),
                        )),
                  ],
                ),
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      resizeToAvoidBottomInset: true,
      //App Bar
      appBar: AppBar(
        title: Text('パブリックチャット\nPublic Chat Room'),
      ),
      body: WebPageShell(
        maxWidth: 1200,
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Container(
            padding: EdgeInsets.all(10),
            child: Column(
              //messages & textfield
              children: [
                SizedBox(height: 10),
                Expanded(
                  child: StreamBuilder<List<ChatMessage>>(
                    stream: _firebaseStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Text('Something went wrong!');
                      } else if (snapshot.hasData) {
                        final messages = snapshot.data!;
                        StringService.warmWebSymbols(
                            messages.expand((m) => [m.text, m.senderName]));

                        return NotificationListener<ScrollNotification>(
                          onNotification: (ScrollNotification notification) {
                            final metrics = notification.metrics;

                            // In a reversed ListView, pixels == 0 is the bottom of the screen.
                            // 只在狀態改變時才 setState，避免捲動時每一幀重建整頁。
                            final isBottom = metrics.pixels <= 200;
                            if (isBottom != _isBottom) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && _isBottom != isBottom) {
                                  setState(() => _isBottom = isBottom);
                                }
                              });
                            }

                            // Trigger loading more messages when reaching the top
                            // (which is maxScrollExtent in a reversed list)
                            // 已載入全部訊息時不再加大查詢，避免重複讀取。
                            if (notification is ScrollEndNotification &&
                                metrics.pixels >=
                                    metrics.maxScrollExtent - 50 &&
                                messages.length >= _messageLimit) {
                              _loadMoreMessages();
                            }

                            return false;
                          },
                          child: ListView.builder(
                            controller: _scrollController,
                            reverse:
                                true, // This forces the newest message to the bottom
                            itemCount: messages.length,
                            itemBuilder: (context, index) =>
                                buildMessage(messages[index], context),
                          ),
                        );
                      } else {
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      }
                    },
                  ),
                ),
                if (_showYukiOption && !_waitingForYuki)
                  // 視為輸入框的一部分：網頁版點到框外會先失焦收鍵盤再彈回，畫面會閃一下。
                  TextFieldTapRegion(
                      child: Padding(
                    padding:
                        const EdgeInsets.only(left: 66, right: 8, bottom: 6),
                    child: SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton(
                        onPressed: _selectYuki,
                        style: OutlinedButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          foregroundColor: Colors.white,
                          backgroundColor: yukiWebSurfaceHigh,
                          side: const BorderSide(color: yukiWebBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          _l10n.yuki_ask,
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  )),
                if (_waitingForYuki || _checkingQuota)
                  Padding(
                    padding:
                        const EdgeInsets.only(left: 66, right: 8, bottom: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _checkingQuota
                              ? _l10n.yuki_checking
                              : _l10n.yuki_searching,
                          style: TextStyle(color: yukiWebMuted),
                        ),
                      ),
                    ),
                  ),
                //textfield（仿主流通訊軟體：輸入框隨內容長高，「問問Yuki」標籤放在輸入框上方）
                Container(
                  padding: kIsWeb
                      ? const EdgeInsets.fromLTRB(4, 6, 4, 6)
                      : const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  decoration: BoxDecoration(
                    color: kIsWeb ? yukiWebSurface : theme_dark,
                    borderRadius: kIsWeb ? BorderRadius.circular(16) : null,
                    border: kIsWeb ? Border.all(color: yukiWebBorder) : null,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.library_music,
                          color: kIsWeb ? yukiWebAccent : theme_purple,
                        ),
                        onPressed: _shareSong,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                          constraints: const BoxConstraints(minHeight: 44),
                          decoration: BoxDecoration(
                            color:
                                kIsWeb ? yukiWebSurfaceHigh : Colors.grey[200],
                            borderRadius: BorderRadius.circular(22),
                            border: kIsWeb
                                ? Border.all(color: yukiWebBorder)
                                : null,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_askMode)
                                TextFieldTapRegion(
                                    child: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: InputChip(
                                    label: Text(_l10n.yuki_ask),
                                    labelStyle: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    backgroundColor: yukiWebSurface,
                                    side:
                                        const BorderSide(color: yukiWebAccent),
                                    deleteIconColor: yukiWebMuted,
                                    deleteButtonTooltipMessage:
                                        _l10n.yuki_ask_cancel,
                                    onDeleted: _writingQuestion
                                        ? null
                                        : () =>
                                            setState(() => _askMode = false),
                                  ),
                                )),
                              TextField(
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(100)
                                ],
                                controller: _text_controller1,
                                focusNode: _composerFocus,
                                onTap: _keepComposerVisible,
                                style: TextStyle(
                                  color: kIsWeb ? Colors.white : theme_dark,
                                  fontSize: 16,
                                  height: 1.35,
                                ),
                                cursorColor:
                                    kIsWeb ? yukiWebAccent : theme_purple,
                                keyboardType: TextInputType.multiline,
                                minLines: 1,
                                maxLines: 5,
                                maxLength: 500,
                                decoration: InputDecoration(
                                  counterText: "",
                                  filled: false,
                                  isDense: true,
                                  contentPadding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  hintText: _askMode
                                      ? _l10n.yuki_ask_hint
                                      : AppLocalizations.of(context)!.type_here,
                                  hintStyle: TextStyle(color: Colors.grey[500]),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          if (_text_controller1.text.isNotEmpty) {
                            _sentMessage();
                          }
                        },
                        icon: Icon(Icons.send),
                        color: kIsWeb ? yukiWebAccent : theme_purple,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      //jump to bottom button
      floatingActionButton: Visibility(
        visible: !_isBottom,
        maintainState: true,
        maintainAnimation: true,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 80),
          child: FloatingActionButton.small(
            backgroundColor: theme_dark_purple,
            elevation: 5,
            child: Icon(
              Icons.arrow_downward,
              color: Colors.white,
              size: 20,
            ),
            onPressed: () {
              _scrollController.animateTo(
                0.0,
                duration: Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            },
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

//build messages
Widget buildMessage(ChatMessage message, BuildContext context) {
  bool isShareSongMessage = false;
  //judge whether is a sharing song message
  if (message.text.startsWith('###song_name###')) isShareSongMessage = true;

  String messageName;
  if (message.senderName!.length > 20) {
    //messageName = message.senderName!.substring(0, 20) + '...';
    messageName = message.senderName!;
  } else {
    messageName = message.senderName!;
  }
  bool isMe = message.sender_uid == InitData.miyukiUser.uid;

  return Container(
    margin: EdgeInsets.only(top: 10),
    child: Column(
      children: [
        //Sender name
        if (!isMe)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                if (!isMe) SizedBox(width: 53),
                SizedBox(
                  width: 200,
                  child: Text(
                    messageName,
                    style: (message.senderName![0] == '❆')
                        ? TextStyle(
                            fontSize: 18,
                            color: theme_light_blue,
                            overflow: TextOverflow.ellipsis)
                        : TextStyle(
                            fontSize: 18,
                            overflow: TextOverflow.ellipsis,
                          ),
                  ),
                ),
              ],
            ),
          ),
        //CircleAvatar
        Row(
          mainAxisAlignment:
              isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMe)
              (message.senderImgUrl != '')
                  ? ClubCachedAvatar(url: message.senderImgUrl, radius: 20)
                  : CircleAvatar(
                      radius: 20,
                      backgroundImage: AssetImage('assets/images/logo.png')),
            SizedBox(
              width: 10,
            ),
            //text bubble
            Container(
              padding: EdgeInsets.all(10),
              constraints: BoxConstraints(maxWidth: 275),
              decoration: BoxDecoration(
                  color: isMe ? theme_purple : theme_dark_grey,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(isMe ? 12 : 0),
                    topRight: Radius.circular(isMe ? 0 : 12),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  )),
              child: (isShareSongMessage)
                  //Share Song Message
                  ? GestureDetector(
                      onTap: () async {
                        //remove label: ###song_name###
                        String final_name = message.text.substring(15);
                        if (kIsWeb) {
                          context.push(WebPaths.song(final_name));
                          return;
                        }
                        //create song object
                        Song shareSong = await Song.readSong(final_name);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (context) => SongPage(
                                  song: shareSong,
                                )));
                      },
                      child: Text(
                        message.text.substring(15).replaceAll('_', ' '),
                        style: TextStyle(
                            fontSize: 20, decoration: TextDecoration.underline),
                      ))
                  //Normal Text Message
                  : Text(
                      message.text,
                    ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Row(
            mainAxisAlignment:
                isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              if (!isMe)
                SizedBox(
                  width: 45,
                ),
              SizedBox(
                width: 8,
              ),
              Text(
                '${message.sentTime.month}/${message.sentTime.day} ${(message.sentTime.hour < 10 ? '0' + message.sentTime.hour.toString() : message.sentTime.hour)}:${(message.sentTime.minute < 10 ? '0' + message.sentTime.minute.toString() : message.sentTime.minute)}',
              ),
              if (InitData.miyukiUser.isAdmin && message.docId != null)
                IconButton(
                  onPressed: () => confirmAdminDelete(
                      context,
                      message.text,
                      () => ChatroomService().deleteMessage(message.docId!)),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        )
      ],
    ),
  );
}
