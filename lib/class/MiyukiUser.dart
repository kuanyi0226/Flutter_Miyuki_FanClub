import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:project5_miyuki/materials/InitData.dart';

class MiyukiUser {
  String? uid;
  String? name;
  String? email;
  bool? vip = false; //set by admin
  bool isAdmin = false; // Firebase Auth 自訂權限 admin，不存在 Firestore
  int? coin = 0;
  String? imgUrl;
  List? collections;
  int? checkInDays = 0;
  String? language; // 介面語言 zh／ja／en，沒有就自動偵測

  MiyukiUser(
      {required this.name,
      required this.email,
      this.vip,
      this.coin,
      this.collections,
      this.checkInDays}) {
    initCollections(this);
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'vip': vip,
        'coin': coin,
        'collections': collections,
        'checkInDays': checkInDays,
      };

  static MiyukiUser fromJson(Map<String, dynamic> json) => MiyukiUser(
        name: json['name'],
        email: json['email'],
        vip: json['vip'],
        coin: (json['coin'] as num?)?.toInt(),
        collections: json['collections'],
        checkInDays: (json['checkInDays'] as num?)?.toInt(),
      )..language = json['language'] as String?;
  //create user(only create once)
  static Future createUser(
      {required String name, required String email}) async {
    MiyukiUser user = MiyukiUser(
        name: name, email: email, vip: false, coin: 1023, checkInDays: 0);
    initCollections(user);
    Map<String, dynamic> userData = user.toJson();
    await FirebaseFirestore.instance
        .collection('miyukiusers')
        .doc(email)
        .set(userData);
  }

  // 管理員查詢會員、設定 VIP（權限由 Firestore 規則把關）；沒有這個會員時回傳 null
  static Future<MiyukiUser?> findMember(String email) async {
    final document = await FirebaseFirestore.instance
        .collection('miyukiusers')
        .doc(email)
        .get();
    return document.exists
        ? (MiyukiUser.fromJson(document.data()!)..email = email)
        : null;
  }

  static Future<void> setVip(String email, bool vip) => FirebaseFirestore
      .instance
      .collection('miyukiusers')
      .doc(email)
      .update({'vip': vip});

  //search user
  static Future<MiyukiUser> readUser(
    String email, {
    bool Function()? isCurrentSession,
  }) async {
    var document = await FirebaseFirestore.instance
        .collection('miyukiusers')
        .doc(email)
        .get();
    if (document.exists) {
      return _readMemberData(document.data()!);
    } else {
      if (isCurrentSession != null) {
        if (!isCurrentSession()) throw StateError('登入狀態已變更');
        await MiyukiUser.createUser(name: 'No Name', email: email);
        if (!isCurrentSession()) throw StateError('登入狀態已變更');
        final created = await document.reference.get();
        final data = created.data();
        if (data == null) throw StateError('無法讀取會員資料');
        return _readMemberData(data);
      }
      User? user = await FirebaseAuth.instance.currentUser;
      print('Can not find the user by email');
      InitData.miyukiUser.coin = 1023;
      await MiyukiUser.createUser(name: 'No Name', email: user!.email!);
      return await MiyukiUser.readUser(user.email!);
    }
  }

  static MiyukiUser _readMemberData(Map<String, dynamic> data) {
    final member = MiyukiUser.fromJson(data);
    initCollections(member);
    initCheckInDays(member);
    return member;
  }

  //Update name
  static Future editUserName(String name) async {
    await FirebaseFirestore.instance
        .collection('miyukiusers')
        .doc(InitData.miyukiUser.email)
        .update({'name': name});
  }

  //Update language（null：改回自動偵測）
  static Future<void> updateLanguage(String? language) async {
    await FirebaseFirestore.instance
        .collection('miyukiusers')
        .doc(InitData.miyukiUser.email)
        .update({'language': language ?? FieldValue.delete()});
    InitData.miyukiUser.language = language;
  }

  //Update collections
  static Future updateCollections(List new_collections) async {
    await FirebaseFirestore.instance
        .collection('miyukiusers')
        .doc(InitData.miyukiUser.email)
        .update({'collections': new_collections});
  }

  //make sure the collections are not null
  static void initCollections(MiyukiUser user) {
    if (user.collections == null) {
      user.collections = ['[garment][current]y2006_pink_dress'];
    }
  }

  //make sure the checkInDays are not null
  static void initCheckInDays(MiyukiUser user) {
    if (user.checkInDays == null) {
      user.checkInDays = 0;
    }
  }
}
