import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../anim.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../data.dart';
import '../app_colors.dart';
import '../watermark.dart';
import '../controllers/bookmarks_controller.dart';
import 'search.dart';

// ── Helpers ───────────────────────────────────────────────────────────────────

Future<({String? title, String? desc})> _fetchMeta(String url) async {
  try {
    final uri = Uri.parse(url.startsWith('http') ? url : 'https://$url');
    final r = await http
        .get(uri, headers: {'User-Agent': 'Mozilla/5.0'})
        .timeout(const Duration(seconds: 8));
    final body = r.body;
    final title = RegExp(
      r'<title[^>]*>(.*?)</title>',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(body)?.group(1)?.trim().replaceAll(RegExp(r'\s+'), ' ');
    final metaTag = RegExp(r'<meta[^>]+>', caseSensitive: false)
        .allMatches(body)
        .map((m) => m.group(0)!)
        .where((t) {
          final l = t.toLowerCase();
          return l.contains('name="description"') ||
              l.contains("name='description'");
        })
        .firstOrNull;
    String? desc;
    if (metaTag != null) {
      desc =
          RegExp(
            r'content="([^"]{0,300})"',
            caseSensitive: false,
          ).firstMatch(metaTag)?.group(1)?.trim() ??
          RegExp(
            "content='([^']{0,300})'",
            caseSensitive: false,
          ).firstMatch(metaTag)?.group(1)?.trim();
    }
    return (title: title, desc: desc);
  } catch (_) {
    return (title: null, desc: null);
  }
}

String _domain(String url) {
  try {
    return Uri.parse(url).host.replaceFirst('www.', '');
  } catch (_) {
    return url;
  }
}

Future<void> _openInApp(String url) async {
  final uri = Uri.parse(url.startsWith('http') ? url : 'https://$url');
  await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
}

Future<void> _openExternal(String url) async {
  final uri = Uri.parse(url.startsWith('http') ? url : 'https://$url');
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

// ── Page ──────────────────────────────────────────────────────────────────────

class BookmarksPage extends StatefulWidget {
  const BookmarksPage({super.key});
  @override
  State<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends State<BookmarksPage> {
  final _ctrl = Get.find<BookmarksController>();
  String _filter = 'all';

  List<String> get _cats {
    final s = <String>{};
    for (final b in _ctrl.items) {
      if (b.category.isNotEmpty) s.add(b.category);
    }
    return s.toList()..sort();
  }

  List<Bookmark> get _filtered => _filter == 'all'
      ? _ctrl.items.toList()
      : _ctrl.items.where((b) => b.category == _filter).toList();

  void _delete(Bookmark b) => _ctrl.delete(b);

  void _upsert(Bookmark b) => _ctrl.upsert(b);

  Future<void> _confirmOpen(String url) async {
    final fullUrl = url.startsWith('http') ? url : 'https://$url';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Open Link', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Text(fullUrl, style: TextStyle(fontSize: 12, color: ctx.slate)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Open')),
        ],
      ),
    );
    if (confirmed == true) await _openInApp(url);
  }

  void _showAddSheet() => _showSheet(null);

  void _showSheet(Bookmark? existing) {
    final urlCtrl = TextEditingController(text: existing?.url ?? '');
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.desc ?? '');
    final tagsCtrl = TextEditingController(
      text: existing?.tags.join(', ') ?? '',
    );
    final catCtrl = TextEditingController(
      text: existing?.category == 'general' ? '' : existing?.category ?? '',
    );
    bool fetching = false;
    String? fetchError;
    Timer? debounce;

    Future<void> doFetch(String url, StateSetter ss) async {
      ss(() {
        fetching = true;
        fetchError = null;
      });
      final meta = await _fetchMeta(url);
      ss(() {
        fetching = false;
        if (meta.title != null || meta.desc != null) {
          if (meta.title != null) titleCtrl.text = meta.title!;
          if (meta.desc != null) descCtrl.text = meta.desc!;
        } else {
          fetchError = 'Could not fetch page info';
        }
      });
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          20,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: StatefulBuilder(
          builder: (ctx, ss) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                existing == null ? 'Add Bookmark' : 'Edit Bookmark',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: urlCtrl,
                style: const TextStyle(fontSize: 13),
                keyboardType: TextInputType.url,
                decoration: fieldDecor('https://example.com').copyWith(
                  errorText: fetchError,
                  suffixIcon: fetching
                      ? const Padding(
                          padding: EdgeInsets.all(10),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: kAccent,
                            ),
                          ),
                        )
                      : null,
                ),
                onChanged: (v) {
                  debounce?.cancel();
                  final url = v.trim();
                  if (!url.contains('.') || url.length < 6) return;
                  debounce = Timer(
                    const Duration(milliseconds: 800),
                    () => doFetch(url, ss),
                  );
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: titleCtrl,
                style: const TextStyle(fontSize: 13),
                decoration: fieldDecor('Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                style: const TextStyle(fontSize: 13),
                maxLines: 3,
                minLines: 1,
                decoration: fieldDecor('Description'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tagsCtrl,
                style: const TextStyle(fontSize: 13),
                decoration: fieldDecor('Tags (comma separated)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: catCtrl,
                style: const TextStyle(fontSize: 13),
                decoration: fieldDecor('Category (e.g. Design, AI, Learning…)'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    debounce?.cancel();
                    final url = urlCtrl.text.trim();
                    if (url.isEmpty) return;
                    final title = titleCtrl.text.trim().isEmpty
                        ? _domain(url)
                        : titleCtrl.text.trim();
                    final tags = tagsCtrl.text.trim().isEmpty
                        ? <String>[]
                        : tagsCtrl.text
                              .split(',')
                              .map((t) => t.trim())
                              .where((t) => t.isNotEmpty)
                              .toList();
                    final cat = catCtrl.text.trim().isEmpty
                        ? 'general'
                        : catCtrl.text.trim().toLowerCase();
                    final b = Bookmark(
                      id:
                          existing?.id ??
                          DateTime.now().millisecondsSinceEpoch.toString(),
                      url: url,
                      title: title,
                      desc: descCtrl.text.trim(),
                      category: cat,
                      tags: tags,
                    );
                    _upsert(b);
                    Navigator.pop(ctx);
                  },
                  child: Text(existing == null ? 'Add Bookmark' : 'Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final list = _filtered;
      final cats = _cats;
      return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(
        title: const Text('Bookmarks'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GlobalSearchPage()),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: ['all', ...cats].map((c) {
                final on = _filter == c;
                final label = c == 'all'
                    ? 'All'
                    : '${c[0].toUpperCase()}${c.substring(1)}';
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: on ? kAccent : context.slate,
                      ),
                    ),
                    selected: on,
                    selectedColor: kAccentLight,
                    side: BorderSide(color: on ? kAccentMid : context.border),
                    onSelected: (_) => setState(() => _filter = c),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
      body: DevVaultWatermark(
        child: list.isEmpty
            ? const Center(
                child: Text(
                  'No bookmarks yet. Tap + to add.',
                  style: TextStyle(color: kDim, fontSize: 14),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) => BounceIn(
                  index: i,
                  child: Dismissible(
                    key: Key(list[i].id),
                    direction: DismissDirection.endToStart,
                    confirmDismiss: (_) => showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete bookmark?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: kRed),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    ).then((v) => v ?? false),
                    onDismissed: (_) => _delete(list[i]),
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.delete_outline, color: kRed),
                    ),
                    child: _BookmarkTile(
                      bookmark: list[i],
                      onTap: () => _confirmOpen(list[i].url),
                      onEdit: () => _showSheet(list[i]),
                      onExternal: () => _openExternal(list[i].url),
                    ),
                  ),
                ),
              ),
      ),
      floatingActionButton: PressBounce(
        child: FloatingActionButton.small(
          heroTag: null,
          onPressed: _showAddSheet,
          child: const Icon(Icons.bookmark_add_rounded),
        ),
      ),
    );
    });
  }
}

// ── Tile ──────────────────────────────────────────────────────────────────────

class _BookmarkTile extends StatelessWidget {
  final Bookmark bookmark;
  final VoidCallback onTap, onEdit, onExternal;
  const _BookmarkTile({
    required this.bookmark,
    required this.onTap,
    required this.onEdit,
    required this.onExternal,
  });

  @override
  Widget build(BuildContext context) {
    final b = bookmark;
    final domain = _domain(b.url);
    return SizedBox(
      width: double.infinity,
      child: Card(
        child: Stack(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onTap,
              onLongPress: onEdit,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 40, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      domain,
                      style: const TextStyle(fontSize: 11, color: kDim),
                    ),
                    if (b.desc.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        b.desc,
                        style: const TextStyle(
                          fontSize: 12,
                          color: kSlate,
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (b.tags.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: b.tags.map((t) => _Tag(t)).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                icon: const Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: kDim,
                ),
                onPressed: onExternal,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  const _Tag(this.label);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: kAccentLight,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: kAccentMid),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 10,
        color: kAccent,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
