import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../anim.dart';
import '../data.dart';
import '../app_colors.dart';
import '../watermark.dart';
import '../controllers/roadmap_controller.dart';
import 'notes.dart';
import 'repos.dart';

const _kTeal = kAccent;
const _kTealLight = kAccentLight;

class RoadmapPage extends StatefulWidget {
  const RoadmapPage({super.key});
  @override
  State<RoadmapPage> createState() => _RoadmapPageState();
}

class _RoadmapPageState extends State<RoadmapPage> {
  final _ctrl = Get.find<RoadmapController>();

  void _create() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Roadmap', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, autofocus: true, decoration: fieldDecor('Title')),
          const SizedBox(height: 10),
          TextField(controller: descCtrl, decoration: fieldDecor('Description (optional)'), maxLines: 2),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              _ctrl.add(Roadmap(id: DateTime.now().millisecondsSinceEpoch.toString(), title: name, desc: descCtrl.text.trim()));
              Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _delete(int i) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Roadmap?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Text('Delete "${_ctrl.roadmaps[i].title}"?', style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: () { Navigator.pop(ctx); _ctrl.delete(i); },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Roadmaps')),
      floatingActionButton: PressBounce(child: FloatingActionButton.small(
        heroTag: null,
        onPressed: _create,
        child: const Icon(Icons.add_rounded),
      )),
      body: DevVaultWatermark(child: Obx(() => _ctrl.roadmaps.isEmpty
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              PulseIcon(icon: Icons.route_rounded, color: kDim),
              const SizedBox(height: 8),
              Text('No roadmaps yet', style: TextStyle(color: kSlate)),
            ]))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _ctrl.roadmaps.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) {
                final rm = _ctrl.roadmaps[i];
                final done = rm.steps.where((s) => s.done).length;
                final total = rm.steps.length;
                return BounceIn(index: i, child: Card(
                  child: ListTile(
                    onTap: () async {
                      await Navigator.push(ctx, MaterialPageRoute(builder: (_) => RoadmapDetailScreen(roadmap: rm)));
                      _ctrl.reload();
                    },
                    leading: const Icon(Icons.route_rounded, color: _kTeal),
                    title: Text(rm.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (rm.desc.isNotEmpty) ...[
                        Text(rm.desc, style: TextStyle(fontSize: 11, color: ctx.slate), maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                      ],
                      if (total > 0) Row(children: [
                        Expanded(child: LinearProgressIndicator(
                          value: done / total,
                          backgroundColor: ctx.border,
                          color: _kTeal,
                          minHeight: 4,
                          borderRadius: BorderRadius.circular(2),
                        )),
                        const SizedBox(width: 8),
                        Text('$done/$total', style: TextStyle(fontSize: 11, color: ctx.slate)),
                      ]) else const Text('No steps yet', style: TextStyle(fontSize: 11, color: kDim)),
                    ]),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 20, color: kDim),
                      onPressed: () => _delete(i),
                    ),
                  ),
                ));
              },
            ))),
    );
  }
}

// ── Roadmap Detail ─────────────────────────────────────────────────────────────

class RoadmapDetailScreen extends StatefulWidget {
  final Roadmap roadmap;
  const RoadmapDetailScreen({super.key, required this.roadmap});
  @override
  State<RoadmapDetailScreen> createState() => _RoadmapDetailScreenState();
}

class _RoadmapDetailScreenState extends State<RoadmapDetailScreen> {
  late Roadmap _rm;
  final Set<String> _expanded = {};
  late List<Bookmark> _bookmarks;
  late List<Note> _notes;
  late List<Repo> _repos;
  late List<Snippet> _snippets;

  @override
  void initState() {
    super.initState();
    _rm = widget.roadmap;
    _bookmarks = Storage.getBookmarks();
    _notes = Storage.getNotes();
    _repos = Storage.getRepos();
    _snippets = Storage.getSnippets();
  }

  void _save() => Get.find<RoadmapController>().save();

  void _addStep() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Step', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: TextField(controller: ctrl, autofocus: true, decoration: fieldDecor('Step title')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final t = ctrl.text.trim();
              if (t.isEmpty) return;
              setState(() {
                _rm.steps.add(RoadmapStep(id: DateTime.now().millisecondsSinceEpoch.toString(), title: t));
                _save();
              });
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _editRoadmap() {
    final nameCtrl = TextEditingController(text: _rm.title);
    final descCtrl = TextEditingController(text: _rm.desc);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Roadmap', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, autofocus: true, decoration: fieldDecor('Title')),
          const SizedBox(height: 10),
          TextField(controller: descCtrl, decoration: fieldDecor('Description (optional)'), maxLines: 2),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              setState(() { _rm.title = name; _rm.desc = descCtrl.text.trim(); _save(); });
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _linkItems(RoadmapStep step) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _StepPickerSheet(
        items: step.items,
        bookmarks: _bookmarks,
        notes: _notes,
        repos: _repos,
        snippets: _snippets,
        onChanged: () { setState(() {}); _save(); },
      ),
    );
  }

  Future<void> _openItem(BoxItem item) async {
    switch (item.type) {
      case 'bookmark':
        final b = _bookmarks.where((x) => x.id == item.itemId).firstOrNull;
        if (b == null || !mounted) return;
        final url = b.url.startsWith('http') ? b.url : 'https://${b.url}';
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Open Link', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            content: Text(url, style: const TextStyle(fontSize: 12, color: kSlate)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Open')),
            ],
          ),
        );
        if (ok == true) await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
      case 'note':
        final n = _notes.where((x) => x.id == item.itemId).firstOrNull;
        if (n == null || !mounted) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditorScreen(note: n)));
      case 'repo':
        final r = _repos.where((x) => x.id == item.itemId).firstOrNull;
        if (r == null || !mounted) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => RepoDetailScreen(repo: r, customCats: Storage.getRepoCats())));
      case 'snippet':
        final s = _snippets.where((x) => x.id == item.itemId).firstOrNull;
        if (s == null || !mounted) return;
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
          builder: (_) => _SnippetPreview(snippet: s),
        );
    }
  }

  String _labelFor(BoxItem item) {
    switch (item.type) {
      case 'bookmark': return _bookmarks.where((x) => x.id == item.itemId).firstOrNull?.let((b) => b.title.isNotEmpty ? b.title : b.url) ?? item.itemId;
      case 'note': return _notes.where((x) => x.id == item.itemId).firstOrNull?.title ?? item.itemId;
      case 'repo': return _repos.where((x) => x.id == item.itemId).firstOrNull?.name ?? item.itemId;
      case 'snippet': return _snippets.where((x) => x.id == item.itemId).firstOrNull?.title ?? item.itemId;
      default: return item.itemId;
    }
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'bookmark': return Icons.bookmark_rounded;
      case 'note': return Icons.edit_note_rounded;
      case 'repo': return Icons.grid_view_rounded;
      case 'snippet': return Icons.code_rounded;
      default: return Icons.link_rounded;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'bookmark': return kAccent;
      case 'note': return kGreen;
      case 'repo': return const Color(0xFF7C3AED);
      case 'snippet': return kAmber;
      default: return kSlate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _rm.steps.where((s) => s.done).length;
    final total = _rm.steps.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(_rm.title),
        actions: [
          IconButton(icon: const Icon(Icons.playlist_add_rounded, size: 22), onPressed: _addStep, tooltip: 'Add step'),
          IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: _editRoadmap),
        ],
      ),
      body: DevVaultWatermark(child: _rm.steps.isEmpty
          ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.format_list_numbered_rounded, size: 48, color: kDim),
              SizedBox(height: 8),
              Text('Tap the list icon to add steps', style: TextStyle(color: kSlate)),
            ]))
          : ListView(padding: const EdgeInsets.all(16), children: [
              if (_rm.desc.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _kTealLight, borderRadius: BorderRadius.circular(10), border: Border.all(color: _kTeal.withValues(alpha: 0.3))),
                  child: Text(_rm.desc, style: TextStyle(fontSize: 13, color: context.text, height: 1.5)),
                ),
              if (total > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(children: [
                    Expanded(child: LinearProgressIndicator(value: done / total, backgroundColor: context.border, color: _kTeal, minHeight: 6, borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 10),
                    Text('$done / $total', style: TextStyle(fontSize: 12, color: context.slate, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ...List.generate(_rm.steps.length, (i) {
                final step = _rm.steps[i];
                final isExpanded = _expanded.contains(step.id);
                return BounceIn(index: i, child: Dismissible(
                  key: ValueKey(step.id),
                  direction: DismissDirection.endToStart,
                  onDismissed: (_) { setState(() { _rm.steps.removeAt(i); _save(); }); },
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 16),
                    decoration: BoxDecoration(color: kRed.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.delete_outline_rounded, color: kRed),
                  ),
                  child: Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ListTile(
                        contentPadding: const EdgeInsets.only(left: 4, right: 12),
                        leading: Checkbox(
                          value: step.done,
                          activeColor: _kTeal,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                          onChanged: (v) { setState(() { step.done = v ?? false; _save(); }); },
                        ),
                        title: Text(
                          '${i + 1}. ${step.title}',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, decoration: step.done ? TextDecoration.lineThrough : null, color: step.done ? context.dim : context.text),
                        ),
                        subtitle: step.items.isNotEmpty
                            ? Text('${step.items.length} resource${step.items.length == 1 ? '' : 's'}', style: TextStyle(fontSize: 11, color: context.slate))
                            : null,
                        trailing: IconButton(
                          icon: Icon(isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 20, color: kDim),
                          onPressed: () => setState(() { isExpanded ? _expanded.remove(step.id) : _expanded.add(step.id); }),
                        ),
                      ),
                      if (isExpanded)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Divider(height: 1),
                            const SizedBox(height: 8),
                            ...step.items.map((item) => ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                              onTap: () => _openItem(item),
                              leading: Icon(_iconFor(item.type), size: 18, color: _colorFor(item.type)),
                              title: Text(_labelFor(item), style: const TextStyle(fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                              trailing: IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18, color: kDim),
                                onPressed: () => setState(() { step.items.removeWhere((x) => x.type == item.type && x.itemId == item.itemId); _save(); }),
                              ),
                            )),
                            TextButton.icon(
                              onPressed: () => _linkItems(step),
                              icon: const Icon(Icons.link_rounded, size: 16),
                              label: const Text('Link resources', style: TextStyle(fontSize: 12)),
                              style: TextButton.styleFrom(foregroundColor: _kTeal, padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                            ),
                          ]),
                        ),
                    ]),
                  ),
                ));
              }),
            ])),
    );
  }
}

// ── Step Picker Sheet ──────────────────────────────────────────────────────────

class _StepPickerSheet extends StatefulWidget {
  final List<BoxItem> items;
  final List<Bookmark> bookmarks;
  final List<Note> notes;
  final List<Repo> repos;
  final List<Snippet> snippets;
  final VoidCallback onChanged;
  const _StepPickerSheet({required this.items, required this.bookmarks, required this.notes, required this.repos, required this.snippets, required this.onChanged});
  @override
  State<_StepPickerSheet> createState() => _StepPickerSheetState();
}

class _StepPickerSheetState extends State<_StepPickerSheet> with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() { super.initState(); _tabs = TabController(length: 4, vsync: this); }
  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  bool _has(String type, String id) => widget.items.any((i) => i.type == type && i.itemId == id);

  void _toggle(String type, String id) {
    setState(() {
      if (_has(type, id)) { widget.items.removeWhere((i) => i.type == type && i.itemId == id); }
      else { widget.items.add(BoxItem(type: type, itemId: id)); }
    });
    widget.onChanged();
  }

  Widget _tile(String type, String id, String title, String? sub) {
    final sel = _has(type, id);
    return ListTile(
      dense: true,
      title: Text(title, style: const TextStyle(fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: sub != null ? Text(sub, style: TextStyle(fontSize: 11, color: context.slate), maxLines: 1, overflow: TextOverflow.ellipsis) : null,
      trailing: Icon(sel ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: sel ? _kTeal : kDim, size: 20),
      onTap: () => _toggle(type, id),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.65,
      child: Column(children: [
        const SizedBox(height: 12),
        Container(width: 36, height: 4, decoration: BoxDecoration(color: context.border, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 12),
        const Text('Link Resources', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: kText)),
        const SizedBox(height: 8),
        TabBar(controller: _tabs, labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), unselectedLabelStyle: const TextStyle(fontSize: 12), tabs: const [Tab(text: 'Bookmarks'), Tab(text: 'Notes'), Tab(text: 'Repos'), Tab(text: 'Snippets')]),
        Expanded(child: TabBarView(controller: _tabs, children: [
          widget.bookmarks.isEmpty ? Center(child: Text('No bookmarks', style: TextStyle(color: context.slate))) : ListView(children: widget.bookmarks.map((b) => _tile('bookmark', b.id, b.title.isNotEmpty ? b.title : b.url, b.url)).toList()),
          widget.notes.isEmpty ? Center(child: Text('No notes', style: TextStyle(color: context.slate))) : ListView(children: widget.notes.map((n) => _tile('note', n.id, n.title, n.date)).toList()),
          widget.repos.isEmpty ? Center(child: Text('No repos', style: TextStyle(color: context.slate))) : ListView(children: widget.repos.map((r) => _tile('repo', r.id, r.name, r.desc.isNotEmpty ? r.desc : null)).toList()),
          widget.snippets.isEmpty ? Center(child: Text('No snippets', style: TextStyle(color: context.slate))) : ListView(children: widget.snippets.map((s) => _tile('snippet', s.id, s.title, s.language)).toList()),
        ])),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.of(context).viewInsets.bottom + 16),
          child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))),
        ),
      ]),
    );
  }
}

// ── Snippet Preview ────────────────────────────────────────────────────────────

class _SnippetPreview extends StatelessWidget {
  final Snippet snippet;
  const _SnippetPreview({required this.snippet});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 20, 16, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(snippet.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: kText))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: kAmberLight, borderRadius: BorderRadius.circular(99), border: Border.all(color: kAmber)), child: Text(snippet.language, style: const TextStyle(fontSize: 10, color: kAmber, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 12),
        Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8), border: Border.all(color: kBorder)), child: Text(snippet.code, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.7, color: kText), maxLines: 10, overflow: TextOverflow.ellipsis)),
      ]),
    );
  }
}

extension _Let<T> on T {
  R let<R>(R Function(T) fn) => fn(this);
}
