import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../navigation/web_paths.dart';
import '../services/string_service.dart';
import '../class/Song.dart';
import '../materials/InitData.dart';
import '../screens/song_page.dart';

class CustomSearchDelegate extends SearchDelegate {
  @override
  List<Widget>? buildActions(BuildContext context) {
    // clear the query
    return [
      IconButton(
          onPressed: () {
            query = '';
          },
          icon: const Icon(Icons.clear))
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    // close and leave the search bar
    return IconButton(
        onPressed: () {
          close(context, null);
        },
        icon: const Icon(Icons.arrow_back));
  }

  @override
  Widget buildResults(BuildContext context) {
    // show the match
    List<String> matchQuery = [];
    for (var song in InitData.allSongs) {
      if (StringService.judgeSearchSongMatched(query, song,
          kana: InitData.songKana[song])) {
        matchQuery.add(song);
      }
    }

    return ListView.builder(
      itemCount: matchQuery.length,
      itemBuilder: (context, index) {
        var result = matchQuery[index];
        var result_display = StringService.dashToSpace(matchQuery[index]);
        return ListTile(
          title: Text(result_display),
          onTap: () async {
            if (kIsWeb) {
              context.push(WebPaths.song(result));
              return;
            }
            Song currSong = await Song.readSong(result);
            Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => SongPage(
                      song: currSong,
                    )));
          },
        );
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    // show the match
    List<String> matchQuery = [];
    for (var song in InitData.allSongs) {
      if (StringService.judgeSearchSongMatched(query, song,
          kana: InitData.songKana[song])) {
        matchQuery.add(song);
      }
    }

    return ListView.builder(
      itemCount: matchQuery.length,
      itemBuilder: (context, index) {
        var result = matchQuery[index];
        var result_display = StringService.dashToSpace(matchQuery[index]);
        return ListTile(
          title: Text(result_display),
          onTap: () async {
            if (kIsWeb) {
              context.push(WebPaths.song(result));
              return;
            }
            Song currSong = await Song.readSong(result);
            Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => SongPage(
                      song: currSong,
                    )));
          },
        );
      },
    );
  }
}
