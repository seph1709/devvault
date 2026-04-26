import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../anim.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import '../data.dart';
import '../app_colors.dart';
import '../watermark.dart';
import '../controllers/notes_controller.dart';
import 'search.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final _ctrl = Get.find<NotesController>();

  void _openNote(BuildContext context, Note? note) async {
    final result = await Navigator.push<Note?>(
      context,
      MaterialPageRoute(builder: (_) => NoteEditorScreen(note: note)),
    );
    if (result == null) return;
    _ctrl.upsert(result);
  }

  Future<void> _importMarkdown() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['md'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final raw = String.fromCharCodes(file.bytes ?? []);
    final lines = raw.split('\n');
    String title = file.name.replaceAll('.md', '');
    String tags = '';
    int contentStart = 0;
    for (int i = 0; i < lines.length; i++) {
      if (i == 0 && lines[i].startsWith('# ')) {
        title = lines[i].substring(2).trim();
        contentStart = 1;
      } else if (lines[i].startsWith('**Tags:**')) {
        tags = lines[i].substring(9).trim();
        contentStart = i + 1;
      } else if (lines[i].trim() == '---') {
        contentStart = i + 1;
        break;
      }
    }
    final content = lines.sublist(contentStart).join('\n').trim();
    final now = DateTime.now();
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final note = Note(
      id: now.millisecondsSinceEpoch.toString(),
      title: title,
      content: content,
      tags: tags,
      date: '${months[now.month - 1]} ${now.day}',
    );
    _ctrl.upsert(note);
  }

  void _delete(Note n) => _ctrl.delete(n);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(
        title: const Text('Notes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'Import .md',
            onPressed: _importMarkdown,
          ),
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GlobalSearchPage()),
            ),
          ),
        ],
      ),
      body: DevVaultWatermark(
        child: Obx(
          () => _ctrl.notes.isEmpty
              ? const Center(
                  child: Text(
                    'No notes yet',
                    style: TextStyle(color: kDim, fontSize: 14),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: _ctrl.notes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final n = _ctrl.notes[i];
                    return BounceIn(
                      index: i,
                      child: Dismissible(
                        key: Key(n.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.delete_outline, color: kRed),
                        ),
                        confirmDismiss: (_) => showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text(
                              'Delete note?',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: kRed,
                                ),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        ).then((v) => v ?? false),
                        onDismissed: (_) => _delete(n),
                        child: Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _openNote(context, n),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 80),
                              child: Padding(
                                padding: const EdgeInsets.all(13),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            n.title,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                          if (n.tags.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              n.tags,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: kAccent,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                          if (n.repoId != null) ...[
                                            const SizedBox(height: 4),
                                            _LinkedRepoChip(repoId: n.repoId!),
                                          ],
                                          if (n.content.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              n.content,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: context.slate,
                                                height: 1.5,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                          const SizedBox(height: 6),
                                          Text(
                                            n.date,
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: context.dim,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
      floatingActionButton: PressBounce(
        child: FloatingActionButton.small(
          heroTag: null,
          onPressed: () => _openNote(context, null),
          child: const Icon(Icons.note_add_rounded),
        ),
      ),
    );
  }
}

class NoteEditorScreen extends StatefulWidget {
  final Note? note;
  const NoteEditorScreen({super.key, this.note});

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  late final TextEditingController _tagsCtrl;
  late bool _viewMode;
  late String _origTitle, _origContent, _origTags;
  String? _repoId;

  bool get _isDirty =>
      !_viewMode &&
      (_titleCtrl.text != _origTitle ||
          _contentCtrl.text != _origContent ||
          _tagsCtrl.text != _origTags ||
          _repoId != widget.note?.repoId);

  @override
  void initState() {
    super.initState();
    _viewMode = widget.note != null;
    _origTitle = widget.note?.title ?? '';
    _origContent = widget.note?.content ?? '';
    _origTags = widget.note?.tags ?? '';
    _repoId = widget.note?.repoId;
    _titleCtrl = TextEditingController(text: _origTitle);
    _contentCtrl = TextEditingController(text: _origContent);
    _tagsCtrl = TextEditingController(text: _origTags);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final now = DateTime.now();
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final note = Note(
      id: widget.note?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      content: _contentCtrl.text.trim(),
      tags: _tagsCtrl.text.trim(),
      date: widget.note?.date ?? '${months[now.month - 1]} ${now.day}',
      repoId: _repoId,
    );
    Navigator.pop(context, note);
  }

  Future<void> _exportMarkdown() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final buffer = StringBuffer();
    buffer.writeln('# $title');
    if (_tagsCtrl.text.trim().isNotEmpty) {
      buffer.writeln('\n**Tags:** ${_tagsCtrl.text.trim()}');
    }
    buffer.writeln('\n---\n');
    buffer.write(_contentCtrl.text.trim());
    final dir = await getTemporaryDirectory();
    final safe = title.replaceAll(RegExp(r'[^\w\s-]'), '').replaceAll(' ', '_');
    final file = File('${dir.path}/$safe.md');
    await file.writeAsString(buffer.toString());
    await Share.shareXFiles([XFile(file.path, mimeType: 'text/markdown')]);
  }

  Future<void> _insertImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    final dir = await getApplicationDocumentsDirectory();
    final imgDir = Directory('${dir.path}/note_images');
    await imgDir.create(recursive: true);
    final ext = picked.path.split('.').last;
    final dest = File(
      '${imgDir.path}/${DateTime.now().millisecondsSinceEpoch}.$ext',
    );
    await File(picked.path).copy(dest.path);
    final md = '\n![](file://${dest.path})\n';
    final pos = _contentCtrl.selection.baseOffset;
    final t = _contentCtrl.text;
    setState(() {
      _contentCtrl.text = pos < 0
          ? t + md
          : t.substring(0, pos) + md + t.substring(pos);
    });
  }

  Widget _imageBuilder(Uri uri, String? title, String? alt) {
    final img = uri.scheme == 'file'
        ? Image.file(File(uri.path), fit: BoxFit.contain)
        : Image.network(uri.toString(), fit: BoxFit.contain);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: img,
    );
  }

  void _pickRepo() {
    final repos = Storage.getRepos();
    if (repos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No repos saved yet'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.6,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Link to Repo',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (_repoId != null)
              ListTile(
                leading: const Icon(
                  Icons.link_off_rounded,
                  size: 20,
                  color: kRed,
                ),
                title: const Text(
                  'Remove link',
                  style: TextStyle(fontSize: 13, color: kRed),
                ),
                onTap: () {
                  setState(() => _repoId = null);
                  Navigator.pop(ctx);
                },
              ),
            Expanded(
              child: ListView(
                children: [
                  ...repos.map((r) {
                    final owner = r.name.contains('/')
                        ? r.name.split('/').first
                        : r.name;
                    final short = r.name.contains('/')
                        ? r.name.split('/').last
                        : r.name;
                    return ListTile(
                      leading: ClipOval(
                        child: Image.network(
                          'https://github.com/$owner.png?size=40',
                          width: 28,
                          height: 28,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const CircleAvatar(
                            radius: 14,
                            backgroundColor: kAccentLight,
                            child: Icon(Icons.person, size: 14, color: kAccent),
                          ),
                        ),
                      ),
                      title: Text(
                        short,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        owner,
                        style: const TextStyle(fontSize: 11, color: kDim),
                      ),
                      trailing: _repoId == r.id
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: kAccent,
                              size: 20,
                            )
                          : null,
                      onTap: () {
                        setState(() => _repoId = r.id);
                        Navigator.pop(ctx);
                      },
                    );
                  }),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCheatsheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Markdown & Tags',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.text,
                ),
              ),
              const SizedBox(height: 12),
              _CheatRow('# H1  /  ## H2  /  ### H3', 'Headings'),
              _CheatRow('**bold**  /  *italic*', 'Emphasis'),
              _CheatRow('`code`  /  ```block```', 'Code'),
              _CheatRow('- item  /  1. item', 'Lists'),
              _CheatRow('> quote', 'Blockquote'),
              _CheatRow('[text](url)', 'Link'),
              _CheatRow('![alt](url or file://path)', 'Image'),
              const Divider(height: 20),
              const Text(
                'Tags',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: kDim,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              _CheatRow('Rust · Memory · OS', 'Separate with  ·  (middle dot)'),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Discard changes?',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'You have unsaved changes.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard', style: TextStyle(color: kRed)),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  static const _noBorder = InputDecoration(
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
  );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _viewMode,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!_isDirty || (await _confirmDiscard() && mounted)) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: context.bg,
        appBar: AppBar(
          title: Text(widget.note == null ? 'New Note' : 'Note'),
          actions: [
            if (!_viewMode) ...[
              IconButton(
                icon: Icon(
                  Icons.link_rounded,
                  color: _repoId != null ? kAccent : null,
                ),
                tooltip: 'Link Repo',
                onPressed: _pickRepo,
              ),
              IconButton(
                icon: const Icon(Icons.help_outline_rounded),
                tooltip: 'Syntax',
                onPressed: _showCheatsheet,
              ),
              IconButton(
                icon: const Icon(Icons.image_outlined),
                onPressed: _insertImage,
              ),
            ],
            if (_titleCtrl.text.trim().isNotEmpty)
              IconButton(
                icon: const Icon(Icons.ios_share_rounded),
                tooltip: 'Export as Markdown',
                onPressed: _exportMarkdown,
              ),
            IconButton(
              icon: Icon(
                _viewMode ? Icons.edit_outlined : Icons.visibility_outlined,
              ),
              onPressed: () => setState(() => _viewMode = !_viewMode),
            ),
            if (!_viewMode)
              TextButton(
                onPressed: _save,
                child: const Text(
                  'Save',
                  style: TextStyle(color: kAccent, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        body: DevVaultWatermark(
          child: _viewMode ? _buildViewer() : _buildEditor(),
        ),
      ),
    );
  }

  Widget _buildEditor() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      TextField(
        controller: _titleCtrl,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 18,
          color: context.text,
        ),
        decoration: _noBorder.copyWith(
          hintText: 'Title',
          hintStyle: const TextStyle(
            color: kDim,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      TextField(
        controller: _tagsCtrl,
        style: const TextStyle(
          fontSize: 12,
          color: kAccent,
          fontWeight: FontWeight.w600,
        ),
        decoration: _noBorder.copyWith(
          hintText: 'Tags (e.g. Rust · Memory)',
          hintStyle: const TextStyle(color: kDim, fontSize: 12),
        ),
      ),
      Divider(color: context.border, height: 24),
      if (_repoId != null) ...[
        _LinkedRepoChip(repoId: _repoId!),
        const SizedBox(height: 8),
      ],
      TextField(
        controller: _contentCtrl,
        maxLines: null,
        minLines: 12,
        style: const TextStyle(fontSize: 13, height: 1.75),
        decoration: _noBorder.copyWith(
          hintText: 'Write your note here…',
          hintStyle: TextStyle(color: context.dim, fontSize: 13),
        ),
      ),
    ],
  );

  Widget _buildViewer() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        _titleCtrl.text,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      if (_tagsCtrl.text.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          _tagsCtrl.text,
          style: const TextStyle(
            fontSize: 12,
            color: kAccent,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
      if (_repoId != null) ...[
        const SizedBox(height: 6),
        _LinkedRepoChip(repoId: _repoId!),
      ],
      Builder(builder: (ctx) => Divider(color: ctx.border, height: 24)),
      Builder(
        builder: (ctx) => MarkdownBody(
          key: ValueKey(_contentCtrl.text),
          data: _contentCtrl.text,
          selectable: true,
          imageBuilder: _imageBuilder,
          styleSheet: MarkdownStyleSheet(
            p: TextStyle(
              fontSize: 13,
              height: 1.75,
              color: Theme.of(ctx).colorScheme.onSurface,
            ),
            h1: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Theme.of(ctx).colorScheme.onSurface,
            ),
            h2: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Theme.of(ctx).colorScheme.onSurface,
            ),
            h3: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Theme.of(ctx).colorScheme.onSurface,
            ),
            code: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: const Color(0xFF334155),
              backgroundColor: ctx.codeBlock,
            ),
            codeblockDecoration: BoxDecoration(
              color: ctx.codeBlock,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: ctx.border),
            ),
            blockquote: TextStyle(
              fontSize: 13,
              color: ctx.slate,
              fontStyle: FontStyle.italic,
            ),
            listBullet: TextStyle(
              fontSize: 13,
              color: Theme.of(ctx).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    ],
  );
}

class _LinkedRepoChip extends StatelessWidget {
  final String repoId;
  const _LinkedRepoChip({required this.repoId});
  @override
  Widget build(BuildContext context) {
    final repo = Storage.getRepos().where((r) => r.id == repoId).firstOrNull;
    if (repo == null) return const SizedBox.shrink();
    final short = repo.name.contains('/')
        ? repo.name.split('/').last
        : repo.name;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: kAccentLight,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: kAccentMid),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.link_rounded, size: 12, color: kAccent),
            const SizedBox(width: 4),
            Text(
              short,
              style: const TextStyle(
                fontSize: 11,
                color: kAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheatRow extends StatelessWidget {
  final String syntax, desc;
  const _CheatRow(this.syntax, this.desc);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            syntax,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: kAccent,
            ),
          ),
        ),
        Text(desc, style: TextStyle(fontSize: 11, color: context.slate)),
      ],
    ),
  );
}
