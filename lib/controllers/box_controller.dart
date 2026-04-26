import 'package:get/get.dart';
import '../data.dart';

class BoxController extends GetxController {
  final boxes = <Box>[].obs;

  @override
  void onInit() {
    super.onInit();
    boxes.assignAll(Storage.getBoxes());
    if (!Storage.isSeeded('boxes')) {
      Storage.markSeeded('boxes');
      if (boxes.isEmpty) {
        boxes.add(Box(
          id: 'box_s1',
          name: 'Dev Resources',
          description: 'Starter collection of useful developer references',
          items: [BoxItem(type: 'bookmark', itemId: 'bm_s1'), BoxItem(type: 'bookmark', itemId: 'bm_s2')],
        ));
        Storage.saveBoxes(boxes);
      }
    }
  }

  void addBox(Box b) {
    boxes.add(b);
    Storage.saveBoxes(boxes);
  }

  void deleteBox(int i) {
    boxes.removeAt(i);
    Storage.saveBoxes(boxes);
  }

  void updateBox(Box b) {
    final idx = boxes.indexWhere((x) => x.id == b.id);
    if (idx >= 0) boxes[idx] = b;
    Storage.saveBoxes(boxes);
  }

  void saveRaw(List<Box> all) {
    boxes.assignAll(all);
    Storage.saveBoxes(all);
  }

  void reload() => boxes.assignAll(Storage.getBoxes());
}
