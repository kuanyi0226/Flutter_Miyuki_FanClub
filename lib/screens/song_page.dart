import 'package:animated_background/animated_background.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:project5_miyuki/services/firebase/analytics_service.dart';
import 'package:project5_miyuki/widgets/RatingCard.dart';
import '../class/MiyukiUser.dart';
import '../materials/InitData.dart';
import '../navigation/web_paths.dart';
import '../navigation/web_session.dart';
import '../screens/yakai/yakai_songlist_page.dart';
import '../services/firebase/report_service.dart';
import 'package:provider/provider.dart';
import '../services/string_service.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import '../class/Concert.dart';
import '../services/custom_search_delegate.dart';
import 'concert/songlist_page.dart';
import 'release_page.dart';
import 'web_song_entry.dart';
import '../class/Song.dart';
import '../widgets/NetworkVideoPlayer.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import '../class/MyDecoder.dart';
import '../materials/colors.dart';
import '../services/translate_service.dart';
import '../widgets/web_page_shell.dart';

class SongPage extends StatefulWidget {
  Song? song;
  Concert? concert;
  int? song_index;

  final Future<(Concert, int)?> Function()? loadVideo;

  SongPage({
    this.loadVideo,
    this.song,
    this.concert,
    this.song_index,
  });

  @override
  State<SongPage> createState() => _SongPageState(
        song: song,
        concert: concert,
        song_index: song_index,
      );
}

class _SongPageState extends State<SongPage> with TickerProviderStateMixin {
  Song? song;
  Concert? concert;
  int? song_index;
  List<String> lyricsList = [' '];
  List<Widget> lyricsTexts = [];
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  _SongPageState({
    this.song,
    this.concert,
    this.song_index,
  });

  @override
  void initState() {
    super.initState();
    //setAnalytics();
    lyricsList = (song!.lyrics_jp ?? '').split('%');
    if (lyricsList.elementAt(0) == '') {
      lyricsTexts.add(Text(
        '歌詞無し No Lyrics',
        style: TextStyle(fontSize: 18),
      ));
    } else {
      for (int i = 0; i < lyricsList.length; i++) {
        lyricsTexts.add(Padding(
          padding: const EdgeInsets.all(8.0),
          child: Align(
            alignment: Alignment.topLeft,
            child: Container(
              child: Text(
                lyricsList.elementAt(i),
                style: TextStyle(fontSize: 15),
              ),
            ),
          ),
        ));
      }
    }
  }

  Future<void> setAnalytics() async {
    if (_analytics == null) print('Analytics is null: Song page');
    await AnalyticsService.turnOnAnalytics(_analytics);
  }

  //analytics
  Future<void> _commentAnalytics(String action) async {
    await _analytics.logEvent(
        name: 'comment',
        parameters: {"song_name": song!.name, "action": action});
  }

  //bottom navigation
  static const _livesTab = 1;
  static const _releasesTab = 2;
  static const _lyricsTab = 3;
  static const _commentsTab = 4;
  int _curr_index = _livesTab;

  void _onTap(int index) {
    if (kIsWeb && index == 0) {
      final router = GoRouter.of(context);
      Navigator.of(context).popUntil((route) => route.isFirst);
      router.go(WebPaths.home);
      return;
    }
    setState(() {
      _curr_index = index;
    });
    //back to home
    if (_curr_index == 0) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  //add comment
  Future _createComment() async {
    //user info
    MiyukiUser miyukiUser =
        await MiyukiUser.readUser(InitData.miyukiUser.email!);

    final commentController = TextEditingController();
    commentController.text = '';
    String snackBarString = AppLocalizations.of(context)!.comment_thank;
    return showDialog(
        context: context,
        builder: (context) => AlertDialog(
              scrollable: true,
              title: Text(
                AppLocalizations.of(context)!.comment,
                style: TextStyle(color: theme_purple, fontSize: 20),
              ),
              content: TextField(
                autofocus: true,
                minLines: 2,
                // 不限行數，讓整個對話框捲動：網頁版輸入框內部捲動後，瀏覽器接收點擊的
                // 隱藏輸入框不會跟著捲，手機上點哪裡指標都會跑到別行
                maxLines: null,
                keyboardType: TextInputType.multiline,
                controller: commentController,
                decoration: InputDecoration(
                    hintText: AppLocalizations.of(context)!.type_here),
              ),
              actions: [
                TextButton(
                    onPressed: () {
                      setState(() {
                        if (commentController.text.length >= 16) {
                          if (kIsWeb ||
                              Provider.of<InternetConnectionStatus>(context,
                                      listen: false) ==
                                  InternetConnectionStatus.connected) {
                            final now = DateTime.now();
                            //newComment: uid + userName + sentTime + comment
                            String userName = (miyukiUser.vip == true)
                                ? ('❆' + miyukiUser.name!)
                                : miyukiUser.name!;
                            String newComment = InitData.miyukiUser.uid! +
                                '%%' +
                                userName +
                                '%%' +
                                '${now.timeZoneName}: ${now.year}/${now.month}/${now.day} ${now.hour}:${now.minute}' +
                                '%%' +
                                commentController.text;
                            Song.addComment(song!.name, newComment);

                            if (song!.comment!.elementAt(0) == '') {
                              //every song's comment was init as ''
                              song!.comment!.clear();
                            }
                            song!.comment!.add(newComment);
                            _commentAnalytics("add");

                            Navigator.of(context).pop();
                            snackBarString =
                                AppLocalizations.of(context)!.comment_thank;
                          } else {
                            snackBarString =
                                AppLocalizations.of(context)!.no_wifi;
                            Navigator.of(context).pop();
                          }
                        } else {
                          snackBarString = AppLocalizations.of(context)!
                              .comment_length_error;
                        }
                      });

                      var snackBar = SnackBar(content: Text(snackBarString));
                      ScaffoldMessenger.of(context).showSnackBar(snackBar);
                    },
                    child: Text(
                      AppLocalizations.of(context)!.send,
                      style: TextStyle(color: theme_purple, fontSize: 18),
                    )),
              ],
            ));
  }

  //delete comment
  Future _deleteComment(String deleteComment) async {
    final commentController = TextEditingController();
    commentController.text = '';
    String snackBarString = AppLocalizations.of(context)!.comment_deleted;
    return showDialog(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(
                AppLocalizations.of(context)!.comment_delete,
                style: TextStyle(color: theme_purple, fontSize: 20),
              ),
              content:
                  Text(AppLocalizations.of(context)!.comment_delete_confirm),
              actions: [
                TextButton(
                    onPressed: () {
                      setState(() {
                        if (kIsWeb ||
                            Provider.of<InternetConnectionStatus>(context,
                                    listen: false) ==
                                InternetConnectionStatus.connected) {
                          //delete from firebase
                          Song.deleteComment(song!.name, deleteComment);
                          //delete from current display
                          for (int i = 0; i < song!.comment!.length; i++) {
                            if (song!.comment!.elementAt(i) == deleteComment) {
                              song!.comment!.removeAt(i); //delete comment
                              break;
                            }
                          }
                          //avoid error: don't let the list be empty
                          if (song!.comment!.isEmpty) {
                            song!.comment!.add('');
                          }
                          _commentAnalytics("delete");
                        } else {
                          snackBarString =
                              AppLocalizations.of(context)!.no_wifi;
                        }

                        //finish
                        Navigator.of(context).pop();
                        var snackBar = SnackBar(content: Text(snackBarString));
                        ScaffoldMessenger.of(context).showSnackBar(snackBar);
                      });
                    },
                    child: Text(
                      AppLocalizations.of(context)!.delete,
                      style: TextStyle(color: Colors.red, fontSize: 18),
                    )),
              ],
            ));
  }

  //report comment
  Future _reportComment(String reportComment) async {
    final reportController = TextEditingController();
    reportController.text = '';
    String snackBarString = '';
    return showDialog(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(
                AppLocalizations.of(context)!.comment_report,
                style: TextStyle(color: theme_purple, fontSize: 20),
              ),
              content: TextField(
                controller: reportController,
                decoration:
                    InputDecoration(hintText: 'Describe this comment...'),
              ),
              actions: [
                TextButton(
                    onPressed: () {
                      setState(() {
                        if (kIsWeb ||
                            Provider.of<InternetConnectionStatus>(context,
                                    listen: false) ==
                                InternetConnectionStatus.connected) {
                          if (reportController.text.length >= 15) {
                            String reportString = 'Song Name: ' +
                                song!.name +
                                ';Comment context: ' +
                                reportComment +
                                ';Report Context: ' +
                                reportController.text;
                            ReportService.createReport(
                                sender: InitData.miyukiUser.uid!,
                                type: 'Comment',
                                text: reportString);
                            _commentAnalytics("report");
                            Navigator.of(context).pop();
                            snackBarString =
                                AppLocalizations.of(context)!.comment_received;
                          } else {
                            snackBarString = AppLocalizations.of(context)!
                                .comment_length_error;
                          }
                        } else {
                          snackBarString =
                              AppLocalizations.of(context)!.no_wifi;
                          Navigator.of(context).pop();
                        }

                        var snackBar = SnackBar(content: Text(snackBarString));
                        ScaffoldMessenger.of(context).showSnackBar(snackBar);
                      });
                    },
                    child: Text(
                      AppLocalizations.of(context)!.report,
                      style: TextStyle(color: Colors.red, fontSize: 18),
                    )),
              ],
            ));
  }

  //switch the video
  Future _switchVideo(String concertYear) async {
    if (kIsWeb) {
      final current = song!;
      if (ModalRoute.of(context)?.settings is Page) {
        context.pushReplacement(WebPaths.song(current.name, concertId: concertYear, occurrence: 1),
            extra: (context.read<WebSession>().generation, current));
      } else {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) =>
            WebSongEntry(songId: current.name, song: current, concertId: concertYear, occurrence: 1)));
      }
      return;
    }
    int newSongIndex = 0;
    Concert? newConcert;
    //get new concert and new song index
    //Concert
    if (concertYear[0] != 'y') {
      newConcert = await Concert.readConcert(concertYear);

      if (newConcert != null) {
        for (int i = 0; i < newConcert.songs!.length; i++) {
          if (newConcert.songs!.elementAt(i).contains(song!.name)) {
            newSongIndex = i + 1; //find song index in new concert
            break;
          }
        }
      }
    }
    //Yakai
    else {
      List<String> newYakaiSongList =
          MyDecoder.getYakaiSongList(yakai: concertYear);
      newConcert = Concert(
        name: MyDecoder.yearToConcertName(concertYear),
        year: concertYear,
        year_index: '0',
        songs: newYakaiSongList,
      );

      for (int i = 0; i < newYakaiSongList.length; i++) {
        if (MyDecoder.songNameToPure(newYakaiSongList.elementAt(i)) ==
            song!.name.trim()) {
          newSongIndex = i + 1;
          break;
        }
      }
    }

    print('Current Concert:' + newConcert.name);
    print('Current song index:' + newSongIndex.toString());

    if (!mounted) return;
    final page = SongPage(
      concert: newConcert,
      song_index: newSongIndex,
      song: song,
    );
    //switch video
    Navigator.pop(context);
    //push without animation
    Navigator.push(
        context,
        PageRouteBuilder(
            transitionDuration: const Duration(seconds: 0),
            pageBuilder: (_, __, ___) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: SizedBox(
          width: 230,
          child: SelectableText(
            StringService.dashToSpace(song!.name),
            style: TextStyle(fontSize: 18),
            minLines: 1,
            maxLines: 3,
          ),
        ),
        actions: [
          IconButton(
              onPressed: () {
                showSearch(context: context, delegate: CustomSearchDelegate());
              },
              icon: const Icon(Icons.search))
        ],
      ),
      body: WebPageShell(
        maxWidth: 1200,
        padding: kIsWeb
            ? const EdgeInsets.symmetric(horizontal: 28, vertical: 18)
            : null,
        child: Stack(
          children: [
            //Background（網頁版不跑每幀重繪的泡泡動畫，避免手機卡頓與耗記憶體）
            if (!kIsWeb)
              AnimatedBackground(
                behaviour: BubblesBehaviour(
                  options: BubbleOptions(
                    bubbleCount: 10,
                    maxTargetRadius: 100,
                  ),
                ),
                vsync: this,
                child: Container(),
              ),
            Column(children: [
              (InitData.miyukiUser.vip == false)
                  ? Container(height: 4) //No vip
                  : widget.loadVideo != null
                      ? SizedBox(height: 245, child: _WebConcertVideo(load: widget.loadVideo!))
                      : (concert == null) //No video
                      ? Container(
                          height: 245,
                          child: Center(
                            child: CircularProgressIndicator(),
                          ),
                        )
                      : Container(
                          height: 245,
                          child: NetworkVideoPlayer(
                            //video
                            concert: concert,
                            index: song_index,
                          ),
                        ),
              SizedBox(height: 5),
              (_curr_index == _livesTab) //bottom bar
                  ? //Live List
                  (song!.live?.isNotEmpty == true && song!.live!.first != '')
                      ? Expanded(
                          child: ListView.builder(
                              itemCount: song!.live!.length,
                              itemBuilder: ((context, index) {
                                //shorten concert name
                                String concertName =
                                    MyDecoder.yearToConcertName(
                                        song!.live!.elementAt(index));

                                return Container(
                                  height: 60,
                                  child: GestureDetector(
                                    onTap: () async {
                                      String concertYear =
                                          song!.live!.elementAt(index);
                                      //Yakai
                                      if (concertYear[0] == 'y') {
                                        Navigator.of(context).push(
                                            MaterialPageRoute(
                                                builder: (context) =>
                                                    YakaiSonglistPage(
                                                        yakai_year:
                                                            concertYear)));
                                      } else {
                                        if (kIsWeb) {
                                          context.push(
                                            WebPaths.concert(concertYear),
                                          );
                                          return;
                                        }
                                        //Concert
                                        //Read the concert tapped
                                        Concert tap_concert =
                                            await Concert.readConcert(
                                                song!.live!.elementAt(index));
                                        //Jump to the correspond concert songlist page
                                        Navigator.of(context).push(
                                            MaterialPageRoute(
                                                builder: (context) =>
                                                    SonglistPage(
                                                      concert: tap_concert,
                                                      concert_type: 'Concert',
                                                    )));
                                      }
                                    },
                                    child: Card(
                                      elevation: 10,
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10.0),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          //Year
                                          Card(
                                            color: theme_dark_grey,
                                            child: Container(
                                              height: 28,
                                              width: 50,
                                              child: Center(
                                                child: Text(
                                                  MyDecoder.yearToConcertYear(
                                                      song!.live!
                                                          .elementAt(index)),
                                                  style:
                                                      TextStyle(fontSize: 15),
                                                ),
                                              ),
                                            ),
                                          ),
                                          //Concert Name
                                          SizedBox(
                                            width: 220,
                                            child: Align(
                                              child: Text(
                                                concertName,
                                                style: TextStyle(fontSize: 13),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ),
                                          (InitData.miyukiUser.vip == false)
                                              ? Container() //not vip
                                              : IconButton(
                                                  onPressed: () async {
                                                    _switchVideo(song!.live!
                                                        .elementAt(index));
                                                  },
                                                  icon: Icon(Icons.music_video))
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              })),
                        )
                      : Text(
                          '公演無し No Live',
                          style: TextStyle(fontSize: 18),
                        )
                  : (_curr_index == _lyricsTab)
                      ? //Lyrics
                      Expanded(
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: const EdgeInsets.all(15),
                              child: Column(
                                children: lyricsTexts,
                              ),
                            ),
                          ),
                        )
                      : (_curr_index == _releasesTab)
                          ? Expanded(child: SongReleaseList(songId: song!.name))
                          : // Comment
                          Expanded(
                              child: CustomScrollView(
                                slivers: <Widget>[
                                  SliverToBoxAdapter(
                                    child: RatingCard(song: song!),
                                  ),
                                  (song!.comment!.elementAt(0) != '')
                                      ? SliverList(
                                          delegate: SliverChildBuilderDelegate(
                                            childCount: song!.comment!.length,
                                            ((context, index) {
                                              //0:uid,1:userName,2:sent time,3:comment
                                              String rawComment = song!.comment!
                                                  .elementAt(index);
                                              List<String> commentSplit =
                                                  rawComment.split('%%');
                                              bool isMine =
                                                  (InitData.miyukiUser.uid ==
                                                      commentSplit[0]);
                                              return CommentTile(
                                                commentRaw: rawComment,
                                                isMyComment: isMine,
                                                onDelete: () async =>
                                                    _deleteComment(rawComment),
                                                onReport: () async =>
                                                    _reportComment(rawComment),
                                              );
                                            }),
                                          ),
                                        )
                                      : SliverToBoxAdapter(
                                          child: Center(
                                            child: Text(
                                              'コメント無し No Comment',
                                              style: TextStyle(fontSize: 18),
                                            ),
                                          ),
                                        ),
                                  SliverToBoxAdapter(
                                      child: SizedBox(height: 30)),
                                ],
                              ),
                            ),
            ]),
          ],
        ),
      ),

      //Add Comment Button
      floatingActionButton: Visibility(
        visible: _curr_index == _commentsTab,
        child: FloatingActionButton.small(
          backgroundColor: theme_purple,
          onPressed: _createComment,
          child: Icon(Icons.add),
        ),
      ),
      //Bottom Bar
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        fixedColor: theme_pink,
        currentIndex: _curr_index,
        items: [
          BottomNavigationBarItem(
              icon: Icon(Icons.home),
              label: AppLocalizations.of(context)!.home),
          BottomNavigationBarItem(
              icon: Icon(Icons.calendar_month),
              label: AppLocalizations.of(context)!.lives),
          BottomNavigationBarItem(
              icon: Icon(Icons.album_outlined),
              label: AppLocalizations.of(context)!.releases),
          BottomNavigationBarItem(
              icon: Icon(Icons.lyrics),
              label: AppLocalizations.of(context)!.lyrics),
          BottomNavigationBarItem(
              icon: Icon(Icons.comment),
              label: AppLocalizations.of(context)!.comment),
        ],
        onTap: (idx) => _onTap(idx),
      ),
    );
  }
}

class CommentTile extends StatefulWidget {
  final String commentRaw;
  final bool isMyComment;
  final VoidCallback onDelete;
  final VoidCallback onReport;

  const CommentTile({
    Key? key,
    required this.commentRaw,
    required this.isMyComment,
    required this.onDelete,
    required this.onReport,
  }) : super(key: key);

  @override
  State<CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<CommentTile> {
  bool _isTranslated = false;
  bool _isLoading = false;
  String? _translatedText;

  @override
  Widget build(BuildContext context) {
    List<String> commentSplit = widget.commentRaw.split('%%');
    String name = commentSplit.elementAt(1);
    String time = commentSplit.elementAt(2);
    String originalText = commentSplit.elementAt(3);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(1.0),
          child: ListTile(
            title: Text(
              name,
              style: (name.isNotEmpty && name[0] == '❆')
                  ? TextStyle(
                      overflow: TextOverflow.ellipsis,
                      fontSize: 18,
                      color: theme_light_blue)
                  : TextStyle(overflow: TextOverflow.ellipsis, fontSize: 18),
            ),
            subtitle: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Time
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                  child: Text(
                    StringService.commentTimeFix(time),
                    style: TextStyle(fontSize: 10, color: Colors.grey[400]),
                  ),
                ),
                // Comment Text
                Text(
                  _isTranslated ? (_translatedText ?? '') : originalText,
                  style: TextStyle(fontSize: 17, color: Colors.white),
                ),
                // Translate Button
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero, // remove default padding
                      minimumSize: const Size(50, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _isLoading
                        ? null // cannot press while loading
                        : () async {
                            // Status 1: currently translated -> show original and reset state
                            if (_isTranslated) {
                              setState(() {
                                _isTranslated = false;
                              });
                            }
                            // Status 2: currently original -> translate and show translation
                            else {
                              // if translation doesn't exist, translate iton
                              if (_translatedText == null) {
                                setState(() {
                                  _isLoading = true;
                                });

                                String result =
                                    await TranslateService.translateText(
                                        originalText);

                                if (mounted) {
                                  setState(() {
                                    _translatedText = result;
                                    _isTranslated = true;
                                    _isLoading = false;
                                  });
                                }
                              }
                              // if translation already exists, just show it
                              else {
                                setState(() {
                                  _isTranslated = true;
                                });
                              }
                            }
                          },
                    child: _isLoading
                        ? const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.grey),
                          )
                        : Text(
                            _isTranslated
                                ? "原文を表示(See original)"
                                : "翻訳(Google Translate)",
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
                          ),
                  ),
                ),
              ],
            ),
            trailing: widget.isMyComment
                ? IconButton(
                    onPressed: widget.onDelete, icon: const Icon(Icons.delete))
                : IconButton(
                    onPressed: widget.onReport, icon: const Icon(Icons.report)),
          ),
        ),
        const Divider(),
      ],
    );
  }
}


class _WebConcertVideo extends StatefulWidget {
  const _WebConcertVideo({required this.load});
  final Future<(Concert, int)?> Function() load;

  @override
  State<_WebConcertVideo> createState() => _WebConcertVideoState();
}

class _WebConcertVideoState extends State<_WebConcertVideo> {
  late Future<(Concert, int)?> _video = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<(Concert, int)?>(
    future: _video,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(child: IconButton(
          tooltip: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
          icon: const Icon(Icons.refresh),
          onPressed: () => setState(() => _video = widget.load()),
        ));
      }
      final video = snapshot.data;
      return video == null ? const Center(child: Icon(Icons.videocam_off_outlined))
          : NetworkVideoPlayer(concert: video.$1, index: video.$2);
    },
  );
}
