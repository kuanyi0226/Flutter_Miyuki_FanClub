import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:project5_miyuki/materials/InitData.dart';

class YukicoinService {
  //add coins
  static Future addCoins(int amount) async {
    String? curr_email = InitData.miyukiUser.email;

    if (InitData.miyukiUser.coin != null && amount != 0 && curr_email != null) {
      try {
        // 用 increment 而不是寫回快取的餘額，避免蓋掉 Yuki Worker 在伺服器端扣的 Coin。
        final doc =
            FirebaseFirestore.instance.collection('miyukiusers').doc(curr_email);
        await doc.update({'coin': FieldValue.increment(amount)});
        final latest = await doc.get();
        InitData.miyukiUser.coin =
            (latest.data()?['coin'] as num?)?.toInt() ??
                InitData.miyukiUser.coin! + amount;
      } catch (e) {}

      print('current yuki coins: \$' + InitData.miyukiUser.coin.toString());
    }
  }
}
