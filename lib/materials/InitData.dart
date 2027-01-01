import 'package:project5_miyuki/class/Yuki_Sekai/PlayerInfo.dart';

import '../class/Concert.dart';
import '../class/MiyukiUser.dart';

class InitData {
  static MiyukiUser miyukiUser = emptyMiyukiUser();
  static const defaultGarment = 'y2006_pink_dress';

  static MiyukiUser emptyMiyukiUser() =>
      MiyukiUser(name: 'No Name', email: 'No data', vip: false);
  static String todaySong = 'No Song';
  //static YukiSekai yukiSekai = YukiSekai();
  static String curr_worldName = 'y2006';
  static String curr_garment = defaultGarment;
  static bool isInSekai = false;
  static List<PlayerInfo> playersInfo = [];
  static bool turnOnEffect = true;
  static String checkinDate = '';
  static List<Concert> concertList = [];

  //const
  static List<String> YAKAIS = [
    'y1989',
    'y1990',
    'y1991',
    'y1992',
    'y1993',
    'y1994',
    'y1995',
    'y1996',
    'y1997',
    'y1998',
    'y2000',
    'y2002',
    'y2004',
    'y2006',
    'y2008',
    'y2009',
    'y2011',
    'y2013',
    'y2014',
    'y2016',
    'y2017',
    'y2019',
  ];

  /// 夜会各場的第一天，「現場」頁用來排序（新增夜会時一併補上）
  static const yakaiFirstDates = {
    'y1989': '1989-11-17',
    'y1990': '1990-11-16',
    'y1991': '1991-11-13',
    'y1992': '1992-11-12',
    'y1993': '1993-11-14',
    'y1994': '1994-11-11',
    'y1995': '1995-11-26',
    'y1996': '1996-11-25',
    'y1997': '1997-11-25',
    'y1998': '1998-11-23',
    'y2000': '2000-11-22',
    'y2002': '2002-11-26',
    'y2004': '2004-01-03',
    'y2006': '2006-01-27',
    'y2008': '2008-11-20',
    'y2009': '2009-11-18',
    'y2011': '2011-11-19',
    'y2013': '2013-11-22',
    'y2014': '2014-11-15',
    'y2016': '2016-11-17',
    'y2017': '2017-11-26',
    'y2019': '2019-01-30',
  };
  static List<String> allSongs = [];

  /// 含漢字的歌名 → 整句讀音（assets/song_kana.json，新增歌曲時一併補上）
  static Map<String, String> songKana = {};
}
