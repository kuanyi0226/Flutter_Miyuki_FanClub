import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:project5_miyuki/class/ChatMessage.dart';
import 'package:project5_miyuki/materials/InitData.dart';

import '../string_service.dart';

/// Yuki 今日提問額度（由 Worker 的 /quota 回傳）。
class YukiQuota {
  final int used, free, userLimit, siteUsed, siteLimit, coin;

  const YukiQuota({
    required this.used,
    required this.free,
    required this.userLimit,
    required this.siteUsed,
    required this.siteLimit,
    required this.coin,
  });

  bool get siteFull => siteUsed >= siteLimit;
  bool get userFull => used >= userLimit;
  bool get needsCoin => used >= free;
  int get freeLeft => (free - used).clamp(0, free);
}

class ChatroomService {
  final String chatRoomId = '2026';
  static const askYukiUrl = String.fromEnvironment('YUKI_ASK_URL');

  Future<Map<String, String>> _yukiHeaders() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null || askYukiUrl.isEmpty) {
      throw StateError('Yuki Ask Mode is unavailable.');
    }
    return {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
  }

  /// 送出提問前查詢今日額度，用來顯示上限提示與 Yuki Coin 確認。
  Future<YukiQuota> fetchYukiQuota() async {
    final response = await http
        .post(Uri.parse(askYukiUrl.replaceFirst(RegExp(r'/ask$'), '/quota')),
            headers: await _yukiHeaders(), body: '{}')
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 403) {
      throw const FormatException('Yuki 詢問模式需要已驗證信箱的 VIP 帳號。');
    }
    if (response.statusCode != 200) {
      throw StateError('Yuki quota failed (${response.statusCode}).');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    int read(String key) => (data[key] as num?)?.toInt() ?? 0;
    final quota = YukiQuota(
      used: read('used'),
      free: read('free'),
      userLimit: read('userLimit'),
      siteUsed: read('siteUsed'),
      siteLimit: read('siteLimit'),
      coin: read('coin'),
    );
    InitData.miyukiUser.coin = quota.coin;
    return quota;
  }

  // create data
  Future<String> createMessage({
    required String sender_email,
    required String text,
    required String senderName,
    required String? senderImgUrl,
  }) async {
    final now = DateTime.now(); // use utc time as the id of chat
    final now_utc = now.toUtc();

    final String messageId = '${now_utc.year}-' +
        '${(now_utc.month < 10) ? '0' + now_utc.month.toString() : now_utc.month}-' +
        '${(now_utc.day < 10) ? '0' + now_utc.day.toString() : now_utc.day}-' +
        '${(now_utc.hour < 10) ? '0' + now_utc.hour.toString() : now_utc.hour}:' +
        '${(now_utc.minute < 10) ? '0' + now_utc.minute.toString() : now_utc.minute}:' +
        '${(now_utc.second < 10) ? '0' + now_utc.second.toString() : now_utc.second}:' +
        '${now_utc.microsecond}';

    final docMessage = FirebaseFirestore.instance
        .collection('public-chat-room')
        .doc(chatRoomId)
        .collection('messages')
        .doc(messageId);

    final message = ChatMessage(
      text: text,
      sender_email: InitData.miyukiUser.email!,
      senderName: senderName,
      senderImgUrl: senderImgUrl,
      sentTime: DateTime(
        now.year,
        now.month,
        now.day,
        now.hour,
        now.minute,
      ),
    );
    final json = message.toJson();

    // create document and write data to Firebase
    await docMessage.set(json);
    return messageId;
  }

  Future<void> askYuki(String messageId, String question,
      {bool confirmCoin = false}) async {
    final response = await http
        .post(
          Uri.parse(askYukiUrl),
          headers: await _yukiHeaders(),
          body: jsonEncode({
            'confirmCoin': confirmCoin,
            'messageId': messageId,
            'songIds': StringService.matchYukiSongIds(
              question,
              InitData.allSongs,
            ),
          }),
        )
        .timeout(const Duration(seconds: 100));
    if (response.statusCode == 429) {
      final code = _responseCode(response.body);
      if (code == 'SITE_DAILY_LIMIT') {
        throw const FormatException('Yuki 今天全站已回答 300 次，請明天再問。');
      }
      if (code == 'USER_DAILY_LIMIT') {
        throw const FormatException('你今天已詢問 30 次，請明天再問。');
      }
      throw const FormatException('詢問太頻繁，請稍後再試。');
    }
    if (response.statusCode == 402) {
      if (_responseCode(response.body) == 'COIN_CONFIRM') {
        throw const FormatException('今天的免費提問已用完，請確認花費 Yuki Coin 後再問一次。');
      }
      throw const FormatException('今天的 5 次免費額度已用完，Yuki Coin 餘額不足。');
    }
    if (response.statusCode == 403) {
      throw const FormatException('Yuki 詢問模式需要已驗證信箱的 VIP 帳號。');
    }
    if (response.statusCode != 200) {
      throw StateError('Yuki request failed (${response.statusCode}).');
    }
    final body = jsonDecode(response.body);
    if (body is Map<String, dynamic> && body['remainingCoin'] is num) {
      InitData.miyukiUser.coin = (body['remainingCoin'] as num).toInt();
    }
  }

  String? _responseCode(String body) {
    try {
      final data = jsonDecode(body);
      return data is Map<String, dynamic> ? data['code'] as String? : null;
    } catch (_) {
      return null;
    }
  }

  // read data
  Stream<List<ChatMessage>> readMessages(int limit) {
    return FirebaseFirestore.instance
        .collection('public-chat-room')
        .doc(chatRoomId)
        .collection('messages')
        .orderBy('sentTime', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ChatMessage.fromJson(doc.data()))
            .toList());
  }
}
