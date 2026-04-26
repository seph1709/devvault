import 'package:get/get.dart';
import '../data.dart';

class SnippetsController extends GetxController {
  final items = <Snippet>[].obs;

  @override
  void onInit() {
    super.onInit();
    items.assignAll(Storage.getSnippets());
    if (!Storage.isSeeded('snips')) {
      Storage.markSeeded('snips');
      if (items.isEmpty) {
        items.assignAll([
          Snippet(
            id: '1',
            title: 'Debounce hook (React)',
            language: 'TypeScript',
            code:
                'function useDebounce<T>(value: T, delay: number) {\n  const [d, setD] = useState(value);\n  useEffect(() => {\n    const t = setTimeout(() => setD(value), delay);\n    return () => clearTimeout(t);\n  }, [value, delay]);\n  return d;\n}',
          ),
          Snippet(
            id: '2',
            title: 'Async retry wrapper',
            language: 'Python',
            code:
                'async def retry(fn, attempts=3, delay=1.0):\n  for i in range(attempts):\n    try: return await fn()\n    except Exception: await asyncio.sleep(delay * 2**i)',
          ),
        ]);
        Storage.saveSnippets(items);
      }
    }
  }

  void add(Snippet s) {
    items.insert(0, s);
    Storage.saveSnippets(items);
  }

  void updateSnippet(Snippet s) {
    final idx = items.indexWhere((x) => x.id == s.id);
    if (idx >= 0) items[idx] = s;
    Storage.saveSnippets(items);
  }

  void delete(Snippet s) {
    items.remove(s);
    Storage.saveSnippets(items);
    Storage.removeFromBoxes('snippet', s.id);
  }
}
