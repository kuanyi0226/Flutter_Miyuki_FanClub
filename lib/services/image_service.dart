import 'dart:typed_data';
import 'package:exif/exif.dart';
import 'package:image/image.dart' as IMG;
import 'package:intl/intl.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:project5_miyuki/materials/InitData.dart';
import 'package:project5_miyuki/materials/web_theme.dart';
import '../screens/setting_system/profile_page.dart';

class ImageService {
  //select a photo from Phone
  static pickImage(ImageSource source) async {
    final ImagePicker _imagePicker = ImagePicker();
    XFile? _file = await _imagePicker.pickImage(source: source);

    if (_file != null) {
      return await _file.readAsBytes();
    }
    print('No Img Selected');
    ProfilePage.imgSelectJudge = 'No Img Selected';
  }

  //store the img to firebase store
  static Future<String> uploadImageToStorage(
      String childName, Uint8List file) async {
    //resize img
    Map<String, dynamic> exif = await readExifFromBytes(file);

    IMG.Image? img = IMG.decodeImage(file);
    if (exif['Image Orientation'].toString() == 'Rotated 90 CW' ||
        exif['Image Orientation'].toString() == 'Rotated 90 CCW') {
      img = IMG.copyRotate(img!, 90);
    }
    IMG.Image resized = IMG.copyResize(img!, height: 200);
    Uint8List resizedImg = Uint8List.fromList(IMG.encodeJpg(resized));

    final FirebaseStorage _storage = FirebaseStorage.instance;

    Reference ref = _storage.ref().child(childName);
    UploadTask uploadTask = ref.putData(resizedImg);
    TaskSnapshot snapshot = await uploadTask;
    String downloadUrl = await snapshot.ref.getDownloadURL();
    return downloadUrl;
  }

  // 首頁廣告圖片（只有管理員能寫入 announcements/）；選圖時已縮小過。
  // 檔名是上傳時間，例如 20261222215930.jpg；檔名不重複，瀏覽器可以長期快取
  static Future<String> uploadAnnouncementImage(XFile file) async {
    final name = DateFormat('yyyyMMddHHmmss').format(DateTime.now());
    final ref = FirebaseStorage.instance.ref('announcements/imgs/$name.jpg');
    await ref.putData(
        toJpg(await file.readAsBytes()),
        SettableMetadata(
            contentType: 'image/jpeg',
            cacheControl: 'public, max-age=31536000'));
    return ref.getDownloadURL();
  }

  // 已經是 jpg 就原檔使用；其他格式轉成 jpg，透明處補上廣告卡片的底色
  static Uint8List toJpg(Uint8List bytes) {
    if (bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) return bytes;
    final image = IMG.decodeImage(bytes);
    if (image == null) throw const FormatException('Unsupported image');
    final canvas = IMG.Image(image.width, image.height)
      ..fill(IMG.getColor(
          yukiWebSurface.red, yukiWebSurface.green, yukiWebSurface.blue));
    IMG.copyInto(canvas, image);
    return Uint8List.fromList(IMG.encodeJpg(canvas, quality: 85));
  }

  static Future<String> saveData({required Uint8List file}) async {
    String resp = 'img: Some error occured';
    try {
      User? user = await FirebaseAuth.instance.currentUser;
      String imgUrl = await uploadImageToStorage('userImg/${user!.uid}', file);
      await user.updatePhotoURL(imgUrl);
      InitData.miyukiUser.imgUrl = imgUrl;
      resp = 'Successfully upload img!';
    } catch (err) {
      resp = err.toString();
    }
    return resp;
  }
}
