import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  // 只存 uid，不存 email，避免其他使用者讀到信箱。
  final String sender_uid;
  String? senderName = '匿名';
  String text = '';
  final DateTime sentTime;
  String? senderImgUrl;
  String? docId;

  ChatMessage({
    required this.sender_uid,
    required this.text,
    this.senderName,
    required this.sentTime,
    required this.senderImgUrl,
    this.docId,
  });

  Map<String, dynamic> toJson() => {
        'sender_uid': sender_uid,
        // 舊版 App 讀取時 sender_email 為必填，留空字串相容，不寫入真實信箱。
        'sender_email': '',
        'senderName': senderName,
        'text': text,
        'sentTime': sentTime,
        'senderImgUrl': senderImgUrl,
      };

  static ChatMessage fromJson(Map<String, dynamic> json) => ChatMessage(
        sender_uid: json['sender_uid'] ?? '',
        senderName: json['senderName'],
        text: json['text'],
        sentTime: (json['sentTime'] as Timestamp).toDate(),
        senderImgUrl: json['senderImgUrl'],
      );
}
