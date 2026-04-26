import 'package:get/get.dart';
import '../data.dart';

class RoadmapController extends GetxController {
  final roadmaps = <Roadmap>[].obs;

  @override
  void onInit() {
    super.onInit();
    roadmaps.assignAll(Storage.getRoadmaps());
  }

  void add(Roadmap r) {
    roadmaps.add(r);
    Storage.saveRoadmaps(roadmaps);
  }

  void delete(int i) {
    roadmaps.removeAt(i);
    Storage.saveRoadmaps(roadmaps);
  }

  void save() {
    Storage.saveRoadmaps(roadmaps);
    roadmaps.refresh();
  }

  void reload() => roadmaps.assignAll(Storage.getRoadmaps());
}
