import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:image/image.dart' as IMG;
import 'package:intl/intl.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:project5_miyuki/materials/InitData.dart';
import 'package:project5_miyuki/materials/web_theme.dart';
import '../screens/setting_system/profile_page.dart';
import '../screens/web_home_viewport.dart'
    if (dart.library.js_interop) '../screens/web_home_viewport_web.dart';

class ImageService {
  //select a photo from Phone
  static pickImage(ImageSource source) async {
    final ImagePicker _imagePicker = ImagePicker();
    // 先由瀏覽器縮小並轉正（大頭貼最後只存高 200 的圖）
    XFile? _file =
        await _imagePicker.pickImage(source: source, maxHeight: 400);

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
    IMG.Image resized = IMG.copyResize(await _decode(file),
        height: 200, interpolation: IMG.Interpolation.average);
    Uint8List resizedImg = Uint8List.fromList(IMG.encodeJpg(resized));

    final FirebaseStorage _storage = FirebaseStorage.instance;

    Reference ref = _storage.ref().child(childName);
    UploadTask uploadTask = uploadBytes(ref, resizedImg);
    TaskSnapshot snapshot = await uploadTask;
    String downloadUrl = await snapshot.ref.getDownloadURL();
    return downloadUrl;
  }

  // 首頁廣告圖片（只有管理員能寫入 announcements/）；選圖時已縮小過。
  // 檔名是上傳時間，例如 20261222215930.jpg；檔名不重複，瀏覽器可以長期快取
  static Future<String> uploadAnnouncementImage(XFile file) async {
    final name = DateFormat('yyyyMMddHHmmss').format(DateTime.now());
    final ref = FirebaseStorage.instance.ref('announcements/imgs/$name.jpg');
    await uploadBytes(
        ref,
        await toJpg(await file.readAsBytes()),
        SettableMetadata(
            contentType: 'image/jpeg',
            cacheControl: 'public, max-age=31536000'));
    return ref.getDownloadURL();
  }

  // 已經是 jpg 就原檔使用；其他格式轉成 jpg，透明處補上廣告卡片的底色
  static Future<Uint8List> toJpg(Uint8List bytes) async {
    if (bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) return bytes;
    final image = await _decode(bytes);
    final canvas = IMG.Image(image.width, image.height)
      ..fill(IMG.getColor(
          yukiWebSurface.red, yukiWebSurface.green, yukiWebSurface.blue));
    IMG.copyInto(canvas, image);
    return Uint8List.fromList(IMG.encodeJpg(canvas, quality: 85));
  }

  // 用瀏覽器的解碼器讀圖；image 套件自己的解碼在 WebAssembly 版不能用
  static Future<IMG.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    final pixels =
        await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    return IMG.Image.fromBytes(
        image.width, image.height, pixels!.buffer.asUint8List());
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
