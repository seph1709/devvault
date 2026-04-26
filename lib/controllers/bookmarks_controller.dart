import 'package:get/get.dart';
import '../data.dart';

class BookmarksController extends GetxController {
  final items = <Bookmark>[].obs;

  @override
  void onInit() {
    super.onInit();
    items.assignAll(Storage.getBookmarks());
    if (!Storage.isSeeded('bm')) {
      Storage.markSeeded('bm');
      if (items.isEmpty) {
        items.assignAll([
          Bookmark(id: 'bm_s1', url: 'https://developer.mozilla.org', title: 'MDN Web Docs', desc: 'Web technology reference for HTML, CSS, and JavaScript', category: 'reference', tags: ['web', 'docs']),
          Bookmark(id: 'bm_s2', url: 'https://roadmap.sh', title: 'roadmap.sh', desc: 'Developer roadmaps and learning guides', category: 'learning', tags: ['roadmap']),
        ]);
        Storage.saveBookmarks(items);
      }
    }
  }

  void upsert(Bookmark b) {
    final idx = items.indexWhere((e) => e.id == b.id);
    idx == -1 ? items.add(b) : items[idx] = b;
    Storage.saveBookmarks(items);
  }

  void delete(Bookmark b) {
    items.remove(b);
    Storage.saveBookmarks(items);
    Storage.removeFromBoxes('bookmark', b.id);
  }
}
