import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data.dart';
import '../app_colors.dart';
import '../watermark.dart';
import '../controllers/repos_controller.dart';
import '../controllers/bookmarks_controller.dart';
import '../controllers/notes_controller.dart';
import '../controllers/snippets_controller.dart';
import 'repos.dart';
import 'notes.dart';

class GlobalSearchPage extends StatefulWidget {
  const GlobalSearchPage({super.key});
  @override
  State<GlobalSearchPage> createState() => _GlobalSearchPageState();
}

class _GlobalSearchPageState extends State<GlobalSearchPage> {
  final _ctrl = TextEditingController();
  String _q = '';

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  bool _m(String s, String q) => s.toLowerCase().contains(q);

  List<Repo> _repos(String q) => Get.find<ReposController>().repos.where((r) =>
      _m(r.name, q) || _m(r.desc, q) || _m(r.lang, q)).toList();

  List<Bookmark> _bookmarks(String q) => Get.find<BookmarksController>().items.where((b) =>
      _m(b.title, q) || _m(b.url, q) || b.tags.any((t) => _m(t, q))).toList();

  List<Note> _notes(String q) => Get.find<NotesController>().notes.where((n) =>
      _m(n.title, q) || _m(n.content, q) || _m(n.tags, q)).toList();

  List<Snippet> _snippets(String q) => Get.find<SnippetsController>().items.where((s) =>
      _m(s.title, q) || _m(s.language, q) || _m(s.code, q)).toList();

  void _showSnippet(Snippet s) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false, initialChildSize: 0.5, maxChildSize: 0.9,
        builder: (_, sc) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              IconButton(
                icon: const Icon(Icons.copy, size: 16, color: kDim),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: s.code));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied!'), duration: Duration(seconds: 1)));
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ]),
            const SizedBox(height: 12),
            Expanded(child: SingleChildScrollView(
              controller: sc,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: context.codeBlock, borderRadius: BorderRadius.circular(8)),
                child: Text(s.code, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Color(0xFF334155), height: 1.7)),
              ),
            )),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final repos = q.isEmpty ? <Repo>[] : _repos(q);
    final bookmarks = q.isEmpty ? <Bookmark>[] : _bookmarks(q);
    final notes = q.isEmpty ? <Note>[] : _notes(q);
    final snippets = q.isEmpty ? <Snippet>[] : _snippets(q);
    final empty = repos.isEmpty && bookmarks.isEmpty && notes.isEmpty && snippets.isEmpty;

    return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          onChanged: (v) => setState(() => _q = v.trim()),
          style: const TextStyle(fontSize: 14),
          decoration: const InputDecoration(
            hintText: 'Search repos, notes, bookmarks, snippets…',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          ),
        ),
        actions: [
          if (_q.isNotEmpty)
            IconButton(icon: const Icon(Icons.close), onPressed: () { _ctrl.clear(); setState(() => _q = ''); }),
        ],
      ),
      body: DevVaultWatermark(child: _q.isEmpty
          ? const Center(child: Text('Type to search across all sections', style: TextStyle(color: kDim, fontSize: 13)))
          : empty
              ? const Center(child: Text('No results found', style: TextStyle(color: kDim, fontSize: 13)))
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    if (repos.isNotEmpty) ...[
                      _Header('Repos', Icons.grid_view_rounded, kGreen),
                      ...repos.map((r) => _Tile(
                        icon: Icons.account_tree_rounded, iconColor: kGreen,
                        title: r.name, sub: r.desc.isNotEmpty ? r.desc : r.lang,
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RepoDetailScreen(repo: r))),
                      )),
                    ],
                    if (bookmarks.isNotEmpty) ...[
                      _Header('Bookmarks', Icons.bookmark_rounded, kAmber),
                      ...bookmarks.map((b) => _Tile(
                        icon: Icons.auto_stories_rounded, iconColor: kAmber,
                        title: b.title, sub: b.url,
                        onTap: () => launchUrl(Uri.parse(b.url.startsWith('http') ? b.url : 'https://${b.url}'), mode: LaunchMode.inAppBrowserView),
                      )),
                    ],
                    if (notes.isNotEmpty) ...[
                      _Header('Notes', Icons.history_edu_rounded, const Color(0xFF7C3AED)),
                      ...notes.map((n) => _Tile(
                        icon: Icons.history_edu_rounded, iconColor: const Color(0xFF7C3AED),
                        title: n.title, sub: n.content.isNotEmpty ? n.content : n.tags,
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditorScreen(note: n))),
                      )),
                    ],
                    if (snippets.isNotEmpty) ...[
                      _Header('Snippets', Icons.terminal_rounded, const Color(0xFF0891B2)),
                      ...snippets.map((s) => _Tile(
                        icon: Icons.terminal_rounded, iconColor: const Color(0xFF0891B2),
                        title: s.title, sub: s.language,
                        onTap: () => _showSnippet(s),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy, size: 16, color: kDim),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: s.code));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied!'), duration: Duration(seconds: 1)));
                          },
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                        ),
                      )),
                    ],
                  ],
                )),
    );
  }
}

class _Header extends StatelessWidget {
  final String label; final IconData icon; final Color color;
  const _Header(this.label, this.icon, this.color);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Row(children: [
      Icon(icon, size: 13, color: color),
      const SizedBox(width: 6),
      Text(label.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.6)),
    ]),
  );
}

class _Tile extends StatelessWidget {
  final IconData icon; final Color iconColor;
  final String title, sub;
  final VoidCallback onTap;
  final Widget? trailing;
  const _Tile({required this.icon, required this.iconColor, required this.title, required this.sub, required this.onTap, this.trailing});
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        Container(
          width: 36, height: 36,
          decoration: BoxDecoration(color: iconColor.withAlpha(20), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
          if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 11, color: kSlate), maxLines: 1, overflow: TextOverflow.ellipsis),
        ])),
        if (trailing != null) trailing!,
      ]),
    ),
  );
}
