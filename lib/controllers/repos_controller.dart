import 'package:get/get.dart';
import '../data.dart';

class ReposController extends GetxController {
  final repos      = <Repo>[].obs;
  final customCats = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    customCats.assignAll(Storage.getRepoCats());
    repos.assignAll(Storage.getRepos());
    if (repos.isEmpty) {
      repos.assignAll([
        Repo(id: '1', name: 'shadcn-ui/ui', desc: 'Beautifully designed components built with Radix and Tailwind.', lang: 'TypeScript', category: 'frontend', stars: 62000, htmlUrl: 'https://github.com/shadcn-ui/ui'),
        Repo(id: '2', name: 'fastapi/fastapi', desc: 'High-performance Python API framework.', lang: 'Python', category: 'backend', stars: 73000, htmlUrl: 'https://github.com/fastapi/fastapi'),
        Repo(id: '3', name: 'excalidraw/excalidraw', desc: 'Virtual whiteboard for sketching hand-drawn diagrams.', lang: 'TypeScript', category: 'tools', stars: 79000, htmlUrl: 'https://github.com/excalidraw/excalidraw'),
      ]);
      Storage.saveRepos(repos);
    }
  }

  void upsert(Repo r) {
    final idx = repos.indexWhere((e) => e.id == r.id);
    idx == -1 ? repos.add(r) : repos[idx] = r;
    Storage.saveRepos(repos);
  }

  void delete(Repo r) {
    repos.remove(r);
    Storage.saveRepos(repos);
    Storage.removeFromBoxes('repo', r.id);
  }

  void saveCustomCats(List<String> cats) {
    customCats.assignAll(cats);
    Storage.saveRepoCats(cats);
  }
}
