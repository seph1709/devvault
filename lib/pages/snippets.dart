import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../anim.dart';
import '../data.dart';
import '../app_colors.dart';
import '../watermark.dart';
import '../syntax.dart';
import '../controllers/snippets_controller.dart';
import 'search.dart';

const _langColors = {
  'TypeScript': Color(0xFF3178C6),
  'JavaScript': Color(0xFFF7DF1E),
  'Python': Color(0xFF3572A5),
  'Rust': Color(0xFFdea584),
  'Dart': Color(0xFF00B4AB),
  'Go': Color(0xFF00ADD8),
  'Java': Color(0xFFB07219),
  'Swift': Color(0xFFFA7343),
  'Kotlin': Color(0xFF7F52FF),
  'CSS': Color(0xFF563D7C),
};

class SnippetsPage extends StatefulWidget {
  const SnippetsPage({super.key});

  @override
  State<SnippetsPage> createState() => _SnippetsPageState();
}

class _SnippetsPageState extends State<SnippetsPage> {
  final _ctrl = Get.find<SnippetsController>();
  final _expanded = <String>{};

  void _showAddSheet([Snippet? editing]) {
    final titleCtrl = TextEditingController(text: editing?.title ?? '');
    final codeCtrl = TextEditingController(text: editing?.code ?? '');
    String lang = editing?.language ?? 'TypeScript';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 20, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: StatefulBuilder(
          builder: (ctx, ss) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(editing == null ? 'Add Snippet' : 'Edit Snippet', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 14),
              TextField(controller: titleCtrl, decoration: fieldDecor('Title'), style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: lang,
                decoration: fieldDecor('Language'),
                style: const TextStyle(fontSize: 13, color: kText),
                items: _langColors.keys.map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
                onChanged: (v) => ss(() => lang = v!),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: codeCtrl,
                maxLines: 6,
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                decoration: fieldDecor('Code'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) return;
                    final s = Snippet(
                      id: editing?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
                      title: title, language: lang, code: codeCtrl.text,
                    );
                    editing == null ? _ctrl.add(s) : _ctrl.updateSnippet(s);
                    Navigator.pop(ctx);
                  },
                  child: Text(editing == null ? 'Add Snippet' : 'Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _delete(Snippet s) => _ctrl.delete(s);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(title: const Text('Snippets'), actions: [IconButton(icon: const Icon(Icons.search_rounded), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GlobalSearchPage())))]),
      body: DevVaultWatermark(child: Obx(() => _ctrl.items.isEmpty
          ? const Center(child: Text('No snippets yet', style: TextStyle(color: kDim, fontSize: 14)))
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: _ctrl.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final s = _ctrl.items[i];
                final langColor = _langColors[s.language] ?? kAccent;
                final open = _expanded.contains(s.id);
                return BounceIn(index: i, child: Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: open
                            ? const BorderRadius.vertical(top: Radius.circular(10))
                            : BorderRadius.circular(10),
                        onTap: () => setState(() => open ? _expanded.remove(s.id) : _expanded.add(s.id)),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(13, 12, 8, 10),
                          child: Row(
                            children: [
                              Expanded(child: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: langColor.withAlpha(20),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: langColor.withAlpha(60)),
                                ),
                                child: Text(s.language, style: TextStyle(fontSize: 10, color: langColor, fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: 4),
                              AnimatedRotation(
                                turns: open ? 0.5 : 0,
                                duration: const Duration(milliseconds: 200),
                                child: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: kDim),
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeInOut,
                        child: open ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.codeBlock,
                            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text.rich(
                                  highlightCode(s.language, s.code),
                                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11, height: 1.7),
                                ),
                              ),
                              Column(children: [
                                IconButton(
                                  icon: const Icon(Icons.copy, size: 16, color: kDim),
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: s.code));
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied!'), duration: Duration(seconds: 1)));
                                  },
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 16, color: kDim),
                                  onPressed: () => _showAddSheet(s),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 16, color: kDim),
                                  onPressed: () => _delete(s),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                ),
                              ]),
                            ],
                          ),
                        ) : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ));
              },
            ))),
      floatingActionButton: PressBounce(child: FloatingActionButton.small(
        heroTag: null,
        onPressed: _showAddSheet,
        child: const Icon(Icons.playlist_add_rounded),
      )),
    );
  }
}
