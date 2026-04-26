import 'package:get/get.dart';
import '../data.dart';

class SettingsController extends GetxController {
  final fontKey  = 'nunito'.obs;
  final watermark = false.obs;

  @override
  void onInit() {
    super.onInit();
    fontKey.value  = Storage.getFont();
    watermark.value = Storage.getWatermark();
  }

  void setFont(String key) {
    fontKey.value = key;
    Storage.saveFont(key);
  }

  void setWatermark(bool v) {
    watermark.value = v;
    Storage.saveWatermark(v);
  }
}
