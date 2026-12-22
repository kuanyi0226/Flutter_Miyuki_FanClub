import 'package:cloud_firestore/cloud_firestore.dart';

class Announcement {
  final String id;
  final String description;
  final String imageUrl;
  final String clickUrl;
  final DateTime timestamp;

  Announcement({
    required this.id,
    required this.description,
    required this.imageUrl,
    required this.clickUrl,
    required this.timestamp,
  });

  factory Announcement.fromJson(Map<String, dynamic> json, String docId) {
    return Announcement(
      id: docId,
      description: json['description'] ?? '',
      imageUrl: json['imageUrl'] ?? '',
      clickUrl: json['clickUrl'] ?? '',
      timestamp: (json['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  static CollectionReference<Map<String, dynamic>> get _collection =>
      FirebaseFirestore.instance.collection('announcements');

  // 首頁輪播顯示的則數；timestamp 越新越前面
  static const homeLimit = 10;

  static Stream<List<Announcement>> watch({int? limit}) {
    final query = _collection.orderBy('timestamp', descending: true);
    return (limit == null ? query : query.limit(limit)).snapshots().map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              Announcement.fromJson(doc.data(), doc.id),
          ],
        );
  }

  // 以下只有管理員有權限寫入（Firestore 規則）。[id] 為 null 時新增，排在最前面
  static Future<void> save({
    String? id,
    required String description,
    required String imageUrl,
    required String clickUrl,
  }) {
    final docId = id ?? DateTime.now().millisecondsSinceEpoch.toString();
    return _collection.doc(docId).set({
      'id': docId,
      'description': description,
      'imageUrl': imageUrl,
      'clickUrl': clickUrl,
      if (id == null) 'timestamp': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> delete(String id) => _collection.doc(id).delete();

  // 交換兩則的時間，等於對調順序
  static Future<void> swap(Announcement a, Announcement b) {
    final batch = FirebaseFirestore.instance.batch()
      ..update(_collection.doc(a.id),
          {'timestamp': Timestamp.fromDate(b.timestamp)})
      ..update(_collection.doc(b.id),
          {'timestamp': Timestamp.fromDate(a.timestamp)});
    return batch.commit();
  }
}
