import 'package:get/get.dart';
import '../data.dart';

class NotesController extends GetxController {
  final notes = <Note>[].obs;

  @override
  void onInit() {
    super.onInit();
    notes.assignAll(Storage.getNotes());
    if (!Storage.isSeeded('notes')) {
      Storage.markSeeded('notes');
      if (notes.isEmpty) {
        notes.assignAll([
          Note(id: 'n_s1', title: 'Welcome to DevVault', content: '## Getting Started\n\nThis is your personal developer knowledge base.\n\n- Save **repos** you find useful\n- Write **notes** with Markdown\n- Store **code snippets**\n- Organize everything with **boxes**', tags: 'welcome, devvault', date: DateTime.now().toIso8601String()),
        ]);
        Storage.saveNotes(notes);
      }
    }
  }

  void upsert(Note n) {
    final idx = notes.indexWhere((e) => e.id == n.id);
    idx == -1 ? notes.insert(0, n) : notes[idx] = n;
    Storage.saveNotes(notes);
  }

  void delete(Note n) {
    notes.remove(n);
    Storage.saveNotes(notes);
    Storage.removeFromBoxes('note', n.id);
  }
}
