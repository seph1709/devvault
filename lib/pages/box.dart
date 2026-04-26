import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../anim.dart';
import '../data.dart';
import '../app_colors.dart';
import '../watermark.dart';
import '../syntax.dart';
import '../controllers/box_controller.dart';
import '../controllers/roadmap_controller.dart';
import 'notes.dart';
import 'repos.dart';
import 'roadmap.dart';

// ── Move helpers ──────────────────────────────────────────────────────────────

Set<String> _folderAndDescendants(BoxFolder f) {
  final ids = <String>{f.id};
  for (final sub in f.subfolders) {
    ids.addAll(_folderAndDescendants(sub));
  }
  return ids;
}

BoxFolder? _findFolder(Box box, String id) {
  BoxFolder? s(List<BoxFolder> fs) {
    for (final f in fs) {
      if (f.id == id) {
        return f;
      }
      final r = s(f.subfolders);
      if (r != null) {
        return r;
      }
    }
    return null;
  }

  return s(box.folders);
}

class BoxPage extends StatefulWidget {
  const BoxPage({super.key});
  @override
  State<BoxPage> createState() => _BoxPageState();
}

class _BoxPageState extends State<BoxPage> {
  final _ctrl = Get.find<BoxController>();

  void _createBox() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'New Box',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: fieldDecor('Box name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: fieldDecor('Description (optional)'),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              _ctrl.addBox(
                Box(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  name: name,
                  description: descCtrl.text.trim(),
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _deleteBox(int i) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Box?',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Delete "${_ctrl.boxes[i].name}"? This cannot be undone.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: () {
              Navigator.pop(ctx);
              _ctrl.deleteBox(i);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Box')),
      floatingActionButton: PressBounce(
        child: FloatingActionButton.small(
          onPressed: _createBox,
          child: const Icon(Icons.create_new_folder_rounded),
        ),
      ),
      body: DevVaultWatermark(
        child: Obx(
          () => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _RoadmapEntryCard(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => RoadmapPage()),
                ),
              ),
              const SizedBox(height: 16),
              if (_ctrl.boxes.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PulseIcon(
                          icon: Icons.folder_open_rounded,
                          color: context.dim,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No boxes yet',
                          style: TextStyle(color: context.slate),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...List.generate(_ctrl.boxes.length, (i) {
                  final box = _ctrl.boxes[i];
                  return BounceIn(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _BoxCard(
                        box: box,
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => BoxDetailScreen(box: box),
                            ),
                          );
                        },
                        onDelete: () => _deleteBox(i),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoxCard extends StatelessWidget {
  final Box box;
  final VoidCallback onTap, onDelete;
  const _BoxCard({
    required this.box,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final fc = box.folders.length;
    final ic = box.items.length;
    final sub = fc > 0
        ? '$fc folder${fc == 1 ? '' : 's'} · $ic item${ic == 1 ? '' : 's'}'
        : '$ic item${ic == 1 ? '' : 's'}';
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.folder_rounded, color: kAmber),
        title: Text(
          box.name,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          sub,
          style: TextStyle(fontSize: 12, color: context.slate),
        ),
        trailing: IconButton(
          icon: Icon(
            Icons.delete_outline_rounded,
            size: 20,
            color: context.dim,
          ),
          onPressed: onDelete,
        ),
      ),
    );
  }
}

class _RoadmapEntryCard extends StatelessWidget {
  final VoidCallback onTap;
  const _RoadmapEntryCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final roadmaps = Get.find<RoadmapController>().roadmaps;
      final total = roadmaps.length;
      final done = roadmaps.fold(
        0,
        (s, r) => s + r.steps.where((st) => st.done).length,
      );
      final totalSteps = roadmaps.fold(0, (s, r) => s + r.steps.length);
      return Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: kAccentLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.route_rounded,
                    color: kAccent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Roadmaps',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        total == 0
                            ? 'No roadmaps yet'
                            : '$total roadmap${total == 1 ? '' : 's'} · $done/$totalSteps steps done',
                        style: TextStyle(fontSize: 12, color: context.slate),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: context.dim),
              ],
            ),
          ),
        ),
      );
    });
  }
}

// ── Box Detail ─────────────────────────────────────────────────────────────────

class BoxDetailScreen extends StatefulWidget {
  final Box box;
  const BoxDetailScreen({super.key, required this.box});
  @override
  State<BoxDetailScreen> createState() => _BoxDetailScreenState();
}

class _BoxDetailScreenState extends State<BoxDetailScreen> {
  late Box _box;

  // cached lists for picking
  late List<Bookmark> _bookmarks;
  late List<Note> _notes;
  late List<Repo> _repos;
  late List<Snippet> _snippets;

  @override
  void initState() {
    super.initState();
    _box = widget.box;
    _bookmarks = Storage.getBookmarks();
    _notes = Storage.getNotes();
    _repos = Storage.getRepos();
    _snippets = Storage.getSnippets();
  }

  bool _selectMode = false;
  final _selItemKeys = <String>{};
  final _selFolderIds = <String>{};
  String _ik(BoxItem i) => '${i.type}:${i.itemId}';
  bool get _hasSelection => _selItemKeys.isNotEmpty || _selFolderIds.isNotEmpty;
  int get _selCount => _selItemKeys.length + _selFolderIds.length;
  void _cancelSelect() => setState(() {
    _selectMode = false;
    _selItemKeys.clear();
    _selFolderIds.clear();
  });

  void _save() => Get.find<BoxController>().updateBox(_box);

  void _editBox() {
    final nameCtrl = TextEditingController(text: _box.name);
    final descCtrl = TextEditingController(text: _box.description);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Edit Box',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: fieldDecor('Box name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: fieldDecor('Description (optional)'),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              setState(() {
                _box = Box(
                  id: _box.id,
                  name: name,
                  description: descCtrl.text.trim(),
                  items: _box.items,
                  folders: _box.folders,
                );
                _save();
              });
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _removeItem(BoxItem item) {
    setState(() {
      _box.items.removeWhere(
        (x) => x.type == item.type && x.itemId == item.itemId,
      );
      _save();
    });
  }

  void _createFolder() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'New Folder',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: fieldDecor('Folder name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              setState(() {
                _box.folders.add(
                  BoxFolder(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    name: name,
                  ),
                );
                _save();
              });
              Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<void> _addItems() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _PickerSheet(
        items: _box.items,
        bookmarks: _bookmarks,
        notes: _notes,
        repos: _repos,
        snippets: _snippets,
        onChanged: () {
          setState(() {});
          _save();
        },
      ),
    );
  }

  Set<String> get _excludedForMove {
    final ids = <String>{};
    for (final fid in _selFolderIds) {
      final f = _box.folders.where((x) => x.id == fid).firstOrNull;
      if (f != null) {
        ids.addAll(_folderAndDescendants(f));
      }
    }
    return ids;
  }

  Future<void> _openMovePicker() async {
    final r = await Navigator.push<(Box, BoxFolder?)>(
      context,
      MaterialPageRoute(
        builder: (_) => MovePickerPage(excludeFolderIds: _excludedForMove),
      ),
    );
    if (r == null || !mounted) {
      return;
    }
    _doMove(r.$1, r.$2);
  }

  void _doMove(Box tgtBox, BoxFolder? tgtFolder) {
    setState(() {
      final items = _selItemKeys
          .map((k) {
            final s = k.indexOf(':');
            return _box.items
                .where(
                  (x) =>
                      x.type == k.substring(0, s) &&
                      x.itemId == k.substring(s + 1),
                )
                .firstOrNull;
          })
          .whereType<BoxItem>()
          .toList();
      final folders = _selFolderIds
          .map((id) => _box.folders.where((f) => f.id == id).firstOrNull)
          .whereType<BoxFolder>()
          .toList();
      for (final i in items) {
        _box.items.removeWhere((x) => x.type == i.type && x.itemId == i.itemId);
      }
      for (final f in folders) {
        _box.folders.removeWhere((x) => x.id == f.id);
      }
      if (tgtBox.id == _box.id) {
        for (final i in items) {
          if (tgtFolder != null) {
            _findFolder(_box, tgtFolder.id)?.items.add(i);
          } else {
            _box.items.add(i);
          }
        }
        for (final f in folders) {
          if (tgtFolder != null) {
            _findFolder(_box, tgtFolder.id)?.subfolders.add(f);
          } else {
            _box.folders.add(f);
          }
        }
        _save();
      } else {
        final all = Storage.getBoxes();
        final si = all.indexWhere((x) => x.id == _box.id);
        if (si >= 0) {
          all[si] = _box;
        }
        final ti = all.indexWhere((x) => x.id == tgtBox.id);
        if (ti >= 0) {
          final dest = tgtFolder != null
              ? _findFolder(all[ti], tgtFolder.id)
              : null;
          for (final i in items) {
            if (dest != null) {
              dest.items.add(i);
            } else {
              all[ti].items.add(i);
            }
          }
          for (final f in folders) {
            if (dest != null) {
              dest.subfolders.add(f);
            } else {
              all[ti].folders.add(f);
            }
          }
        }
        Storage.saveBoxes(all);
      }
      _selectMode = false;
      _selItemKeys.clear();
      _selFolderIds.clear();
    });
  }

  Future<void> _onTapItem(BoxItem item) async {
    switch (item.type) {
      case 'bookmark':
        final b = _bookmarks.where((x) => x.id == item.itemId).firstOrNull;
        if (b == null || !mounted) return;
        final url = b.url.startsWith('http') ? b.url : 'https://${b.url}';
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text(
              'Open Link',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            content: Text(
              url,
              style: TextStyle(fontSize: 12, color: ctx.slate),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Open'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
        }
      case 'note':
        final n = _notes.where((x) => x.id == item.itemId).firstOrNull;
        if (n == null || !mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => NoteEditorScreen(note: n)),
        );
      case 'repo':
        final r = _repos.where((x) => x.id == item.itemId).firstOrNull;
        if (r == null || !mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                RepoDetailScreen(repo: r, customCats: Storage.getRepoCats()),
          ),
        );
      case 'snippet':
        final s = _snippets.where((x) => x.id == item.itemId).firstOrNull;
        if (s == null || !mounted) return;
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (_) => _SnippetSheet(snippet: s),
        );
    }
  }

  String _labelFor(BoxItem item) {
    switch (item.type) {
      case 'bookmark':
        final b = _bookmarks.where((x) => x.id == item.itemId).firstOrNull;
        return b?.title.isNotEmpty == true ? b!.title : b?.url ?? item.itemId;
      case 'note':
        return _notes.where((x) => x.id == item.itemId).firstOrNull?.title ??
            item.itemId;
      case 'repo':
        return _repos.where((x) => x.id == item.itemId).firstOrNull?.name ??
            item.itemId;
      case 'snippet':
        return _snippets.where((x) => x.id == item.itemId).firstOrNull?.title ??
            item.itemId;
      default:
        return item.itemId;
    }
  }

  Widget _buildBody() {
    final hasDesc = _box.description.isNotEmpty;
    if (_box.items.isEmpty && _box.folders.isEmpty && !hasDesc) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PulseIcon(icon: Icons.inbox_rounded, color: context.dim),
            const SizedBox(height: 8),
            Text('Tap + to add items', style: TextStyle(color: context.slate)),
          ],
        ),
      );
    }

    const typeOrder = ['bookmark', 'note', 'repo', 'snippet'];
    const typeLabels = {
      'bookmark': 'Bookmarks',
      'note': 'Notes',
      'repo': 'Repos',
      'snippet': 'Snippets',
    };
    final grouped = <String, List<BoxItem>>{};
    for (final item in _box.items) {
      (grouped[item.type] ??= []).add(item);
    }

    final children = <Widget>[];

    if (hasDesc) {
      children.add(
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: kAccentLight,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: kAccentMid),
          ),
          child: Text(
            _box.description,
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
        ),
      );
    }

    if (_box.folders.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6, top: 4),
          child: Text(
            'Folders',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: kAmber,
              letterSpacing: 0.4,
            ),
          ),
        ),
      );
      for (final folder in _box.folders) {
        children.add(
          Dismissible(
            key: ValueKey('folder-${folder.id}'),
            direction: _selectMode
                ? DismissDirection.none
                : DismissDirection.endToStart,
            confirmDismiss: (_) => showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text(
                  'Delete folder?',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kRed),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            ).then((v) => v ?? false),
            onDismissed: (_) {
              setState(() {
                _box.folders.removeWhere((f) => f.id == folder.id);
                _save();
              });
            },
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: kRed),
            ),
            child: Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: _selectMode
                    ? () => setState(() {
                        if (_selFolderIds.contains(folder.id)) {
                          _selFolderIds.remove(folder.id);
                        } else {
                          _selFolderIds.add(folder.id);
                        }
                      })
                    : () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                FolderDetailScreen(box: _box, folder: folder),
                          ),
                        );
                        setState(() {});
                        _save();
                      },
                onLongPress: _selectMode
                    ? null
                    : () => setState(() {
                        _selectMode = true;
                        _selFolderIds.add(folder.id);
                      }),
                leading: _selectMode
                    ? Icon(
                        _selFolderIds.contains(folder.id)
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: _selFolderIds.contains(folder.id)
                            ? kAccent
                            : context.dim,
                      )
                    : const Icon(Icons.folder_rounded, size: 20, color: kAmber),
                title: Text(
                  folder.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${folder.items.length} item${folder.items.length == 1 ? '' : 's'}',
                  style: TextStyle(fontSize: 11, color: context.slate),
                ),
                trailing: _selectMode
                    ? null
                    : Icon(Icons.chevron_right, size: 16, color: context.dim),
              ),
            ),
          ),
        );
      }
    }

    final orderedTypes = [
      ...typeOrder.where(grouped.containsKey),
      ...grouped.keys.where((t) => !typeOrder.contains(t)),
    ];

    for (final type in orderedTypes) {
      final items = grouped[type]!;
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6, top: 4),
          child: Row(
            children: [
              Text(
                typeLabels[type] ?? type,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _colorFor(type),
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),
      );
      for (final item in items) {
        children.add(
          Dismissible(
            key: ValueKey('${item.type}-${item.itemId}'),
            direction: _selectMode
                ? DismissDirection.none
                : DismissDirection.endToStart,
            confirmDismiss: (_) => showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text(
                  'Remove item?',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kRed),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ).then((v) => v ?? false),
            onDismissed: (_) => _removeItem(item),
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: kRed),
            ),
            child: () {
              final preview = _previewFor(item);
              final iSel = _selItemKeys.contains(_ik(item));
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: _selectMode
                      ? () => setState(() {
                          final k = _ik(item);
                          if (_selItemKeys.contains(k)) {
                            _selItemKeys.remove(k);
                          } else {
                            _selItemKeys.add(k);
                          }
                        })
                      : () => _onTapItem(item),
                  onLongPress: _selectMode
                      ? null
                      : () => setState(() {
                          _selectMode = true;
                          _selItemKeys.add(_ik(item));
                        }),
                  leading: _selectMode
                      ? Icon(
                          iSel
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: iSel ? kAccent : context.dim,
                        )
                      : Icon(
                          _iconFor(item.type),
                          size: 20,
                          color: _colorFor(item.type),
                        ),
                  title: Text(
                    _labelFor(item),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: preview != null
                      ? Text(
                          preview,
                          style: TextStyle(fontSize: 11, color: context.slate),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        )
                      : null,
                  trailing: _selectMode
                      ? null
                      : Icon(Icons.chevron_right, size: 16, color: context.dim),
                ),
              );
            }(),
          ),
        );
      }
    }

    return ListView(padding: const EdgeInsets.all(16), children: children);
  }

  String? _previewFor(BoxItem item) {
    switch (item.type) {
      case 'bookmark':
        final b = _bookmarks.where((x) => x.id == item.itemId).firstOrNull;
        if (b == null) return null;
        return b.desc.isNotEmpty ? b.desc : b.url;
      case 'repo':
        final r = _repos.where((x) => x.id == item.itemId).firstOrNull;
        if (r == null) return null;
        if (r.desc.isNotEmpty) return r.desc;
        return r.lang.isNotEmpty ? r.lang : null;
      case 'note':
        final c =
            _notes
                .where((x) => x.id == item.itemId)
                .firstOrNull
                ?.content
                .trim() ??
            '';
        return c.isNotEmpty ? c : null;
      default:
        return null;
    }
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'bookmark':
        return Icons.bookmark_rounded;
      case 'note':
        return Icons.edit_note_rounded;
      case 'repo':
        return Icons.grid_view_rounded;
      case 'snippet':
        return Icons.code_rounded;
      default:
        return Icons.link_rounded;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'bookmark':
        return kAccent;
      case 'note':
        return kGreen;
      case 'repo':
        return const Color(0xFF7C3AED);
      case 'snippet':
        return kAmber;
      default:
        return kSlate;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _selectMode
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: _cancelSelect,
              ),
              title: Text('$_selCount selected'),
              actions: [
                if (_hasSelection)
                  IconButton(
                    icon: const Icon(Icons.drive_file_move_rounded),
                    onPressed: _openMovePicker,
                    tooltip: 'Move',
                  ),
              ],
            )
          : AppBar(
              title: Text(_box.name),
              leading: const BackButton(),
              actions: [
                IconButton(
                  icon: const Icon(Icons.create_new_folder_outlined, size: 20),
                  onPressed: _createFolder,
                  tooltip: 'New folder',
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: _editBox,
                ),
              ],
            ),
      floatingActionButton: _selectMode
          ? null
          : PressBounce(
              child: FloatingActionButton.small(
                heroTag: null,
                onPressed: _addItems,
                child: const Icon(Icons.add_rounded),
              ),
            ),
      body: DevVaultWatermark(child: _buildBody()),
    );
  }
}

// ── Picker Sheet ───────────────────────────────────────────────────────────────

class _PickerSheet extends StatefulWidget {
  final List<BoxItem> items;
  final List<Bookmark> bookmarks;
  final List<Note> notes;
  final List<Repo> repos;
  final List<Snippet> snippets;
  final VoidCallback onChanged;
  const _PickerSheet({
    required this.items,
    required this.bookmarks,
    required this.notes,
    required this.repos,
    required this.snippets,
    required this.onChanged,
  });
  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  bool _has(String type, String id) =>
      widget.items.any((i) => i.type == type && i.itemId == id);

  void _toggle(String type, String id) {
    setState(() {
      if (_has(type, id)) {
        widget.items.removeWhere((i) => i.type == type && i.itemId == id);
      } else {
        widget.items.add(BoxItem(type: type, itemId: id));
      }
    });
    widget.onChanged();
  }

  Widget _tile(String type, String id, String title, String? sub) {
    final selected = _has(type, id);
    return ListTile(
      dense: true,
      title: Text(
        title,
        style: const TextStyle(fontSize: 13),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: sub != null
          ? Text(
              sub,
              style: TextStyle(fontSize: 11, color: context.slate),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      trailing: Icon(
        selected
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded,
        color: selected ? kAccent : context.dim,
        size: 20,
      ),
      onTap: () => _toggle(type, id),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.65,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: context.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Add Items',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          TabBar(
            controller: _tabs,
            labelStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: const TextStyle(fontSize: 12),
            tabs: const [
              Tab(text: 'Bookmarks'),
              Tab(text: 'Notes'),
              Tab(text: 'Repos'),
              Tab(text: 'Snippets'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                // Bookmarks
                widget.bookmarks.isEmpty
                    ? Center(
                        child: Text(
                          'No bookmarks',
                          style: TextStyle(color: context.slate),
                        ),
                      )
                    : ListView(
                        children: widget.bookmarks
                            .map(
                              (b) => _tile(
                                'bookmark',
                                b.id,
                                b.title.isNotEmpty ? b.title : b.url,
                                b.url,
                              ),
                            )
                            .toList(),
                      ),
                // Notes
                widget.notes.isEmpty
                    ? Center(
                        child: Text(
                          'No notes',
                          style: TextStyle(color: context.slate),
                        ),
                      )
                    : ListView(
                        children: widget.notes
                            .map((n) => _tile('note', n.id, n.title, n.date))
                            .toList(),
                      ),
                // Repos
                widget.repos.isEmpty
                    ? Center(
                        child: Text(
                          'No repos',
                          style: TextStyle(color: context.slate),
                        ),
                      )
                    : ListView(
                        children: widget.repos
                            .map(
                              (r) => _tile(
                                'repo',
                                r.id,
                                r.name,
                                r.desc.isNotEmpty ? r.desc : null,
                              ),
                            )
                            .toList(),
                      ),
                // Snippets
                widget.snippets.isEmpty
                    ? Center(
                        child: Text(
                          'No snippets',
                          style: TextStyle(color: context.slate),
                        ),
                      )
                    : ListView(
                        children: widget.snippets
                            .map(
                              (s) =>
                                  _tile('snippet', s.id, s.title, s.language),
                            )
                            .toList(),
                      ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Folder Detail ─────────────────────────────────────────────────────────────

class FolderDetailScreen extends StatefulWidget {
  final Box box;
  final BoxFolder folder;
  const FolderDetailScreen({
    super.key,
    required this.box,
    required this.folder,
  });
  @override
  State<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends State<FolderDetailScreen> {
  late BoxFolder _folder;
  late Box _box;
  late List<Bookmark> _bookmarks;
  late List<Note> _notes;
  late List<Repo> _repos;
  late List<Snippet> _snippets;

  @override
  void initState() {
    super.initState();
    _folder = widget.folder;
    _box = widget.box;
    _bookmarks = Storage.getBookmarks();
    _notes = Storage.getNotes();
    _repos = Storage.getRepos();
    _snippets = Storage.getSnippets();
  }

  bool _selectMode = false;
  final _selItemKeys = <String>{};
  final _selFolderIds = <String>{};
  String _ik(BoxItem i) => '${i.type}:${i.itemId}';
  bool get _hasSelection => _selItemKeys.isNotEmpty || _selFolderIds.isNotEmpty;
  int get _selCount => _selItemKeys.length + _selFolderIds.length;
  void _cancelSelect() => setState(() {
    _selectMode = false;
    _selItemKeys.clear();
    _selFolderIds.clear();
  });

  void _save() => Get.find<BoxController>().updateBox(_box);

  void _renameFolder() {
    final ctrl = TextEditingController(text: _folder.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Rename Folder',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: fieldDecor('Folder name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              setState(() {
                _folder.name = name;
                _save();
              });
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _createSubfolder() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'New Folder',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: fieldDecor('Folder name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              setState(() {
                _folder.subfolders.add(
                  BoxFolder(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    name: name,
                  ),
                );
                _save();
              });
              Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _removeItem(BoxItem item) {
    setState(() {
      _folder.items.removeWhere(
        (x) => x.type == item.type && x.itemId == item.itemId,
      );
      _save();
    });
  }

  Future<void> _addItems() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _PickerSheet(
        items: _folder.items,
        bookmarks: _bookmarks,
        notes: _notes,
        repos: _repos,
        snippets: _snippets,
        onChanged: () {
          setState(() {});
          _save();
        },
      ),
    );
  }

  Set<String> get _excludedForMove {
    final ids = <String>{};
    for (final fid in _selFolderIds) {
      final f = _folder.subfolders.where((x) => x.id == fid).firstOrNull;
      if (f != null) {
        ids.addAll(_folderAndDescendants(f));
      }
    }
    return ids;
  }

  Future<void> _openMovePicker() async {
    final r = await Navigator.push<(Box, BoxFolder?)>(
      context,
      MaterialPageRoute(
        builder: (_) => MovePickerPage(excludeFolderIds: _excludedForMove),
      ),
    );
    if (r == null || !mounted) {
      return;
    }
    _doMove(r.$1, r.$2);
  }

  void _doMove(Box tgtBox, BoxFolder? tgtFolder) {
    setState(() {
      final items = _selItemKeys
          .map((k) {
            final s = k.indexOf(':');
            return _folder.items
                .where(
                  (x) =>
                      x.type == k.substring(0, s) &&
                      x.itemId == k.substring(s + 1),
                )
                .firstOrNull;
          })
          .whereType<BoxItem>()
          .toList();
      final folders = _selFolderIds
          .map((id) => _folder.subfolders.where((f) => f.id == id).firstOrNull)
          .whereType<BoxFolder>()
          .toList();
      for (final i in items) {
        _folder.items.removeWhere(
          (x) => x.type == i.type && x.itemId == i.itemId,
        );
      }
      for (final f in folders) {
        _folder.subfolders.removeWhere((x) => x.id == f.id);
      }
      if (tgtBox.id == _box.id) {
        for (final i in items) {
          if (tgtFolder != null) {
            _findFolder(_box, tgtFolder.id)?.items.add(i);
          } else {
            _box.items.add(i);
          }
        }
        for (final f in folders) {
          if (tgtFolder != null) {
            _findFolder(_box, tgtFolder.id)?.subfolders.add(f);
          } else {
            _box.folders.add(f);
          }
        }
        _save();
      } else {
        final all = Storage.getBoxes();
        final si = all.indexWhere((x) => x.id == _box.id);
        if (si >= 0) {
          all[si] = _box;
        }
        final ti = all.indexWhere((x) => x.id == tgtBox.id);
        if (ti >= 0) {
          final dest = tgtFolder != null
              ? _findFolder(all[ti], tgtFolder.id)
              : null;
          for (final i in items) {
            if (dest != null) {
              dest.items.add(i);
            } else {
              all[ti].items.add(i);
            }
          }
          for (final f in folders) {
            if (dest != null) {
              dest.subfolders.add(f);
            } else {
              all[ti].folders.add(f);
            }
          }
        }
        Storage.saveBoxes(all);
      }
      _selectMode = false;
      _selItemKeys.clear();
      _selFolderIds.clear();
    });
  }

  Future<void> _onTapItem(BoxItem item) async {
    switch (item.type) {
      case 'bookmark':
        final b = _bookmarks.where((x) => x.id == item.itemId).firstOrNull;
        if (b == null || !mounted) return;
        final url = b.url.startsWith('http') ? b.url : 'https://${b.url}';
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text(
              'Open Link',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            content: Text(
              url,
              style: TextStyle(fontSize: 12, color: ctx.slate),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Open'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
        }
      case 'note':
        final n = _notes.where((x) => x.id == item.itemId).firstOrNull;
        if (n == null || !mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => NoteEditorScreen(note: n)),
        );
      case 'repo':
        final r = _repos.where((x) => x.id == item.itemId).firstOrNull;
        if (r == null || !mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                RepoDetailScreen(repo: r, customCats: Storage.getRepoCats()),
          ),
        );
      case 'snippet':
        final s = _snippets.where((x) => x.id == item.itemId).firstOrNull;
        if (s == null || !mounted) return;
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (_) => _SnippetSheet(snippet: s),
        );
    }
  }

  String _labelFor(BoxItem item) {
    switch (item.type) {
      case 'bookmark':
        final b = _bookmarks.where((x) => x.id == item.itemId).firstOrNull;
        return b?.title.isNotEmpty == true ? b!.title : b?.url ?? item.itemId;
      case 'note':
        return _notes.where((x) => x.id == item.itemId).firstOrNull?.title ??
            item.itemId;
      case 'repo':
        return _repos.where((x) => x.id == item.itemId).firstOrNull?.name ??
            item.itemId;
      case 'snippet':
        return _snippets.where((x) => x.id == item.itemId).firstOrNull?.title ??
            item.itemId;
      default:
        return item.itemId;
    }
  }

  Widget _buildBody() {
    if (_folder.items.isEmpty && _folder.subfolders.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PulseIcon(icon: Icons.inbox_rounded, color: context.dim),
            const SizedBox(height: 8),
            Text('Tap + to add items', style: TextStyle(color: context.slate)),
          ],
        ),
      );
    }

    const typeOrder = ['bookmark', 'note', 'repo', 'snippet'];
    const typeLabels = {
      'bookmark': 'Bookmarks',
      'note': 'Notes',
      'repo': 'Repos',
      'snippet': 'Snippets',
    };
    final grouped = <String, List<BoxItem>>{};
    for (final item in _folder.items) {
      (grouped[item.type] ??= []).add(item);
    }

    final children = <Widget>[];

    if (_folder.subfolders.isNotEmpty) {
      children.add(
        const Padding(
          padding: EdgeInsets.only(bottom: 6, top: 4),
          child: Text(
            'Folders',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: kAmber,
              letterSpacing: 0.4,
            ),
          ),
        ),
      );
      for (final sub in _folder.subfolders) {
        children.add(
          Dismissible(
            key: ValueKey('folder-${sub.id}'),
            direction: _selectMode
                ? DismissDirection.none
                : DismissDirection.endToStart,
            confirmDismiss: (_) => showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text(
                  'Delete folder?',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kRed),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            ).then((v) => v ?? false),
            onDismissed: (_) {
              setState(() {
                _folder.subfolders.removeWhere((f) => f.id == sub.id);
                _save();
              });
            },
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                color: kRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: kRed),
            ),
            child: Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: _selectMode
                    ? () => setState(() {
                        if (_selFolderIds.contains(sub.id)) {
                          _selFolderIds.remove(sub.id);
                        } else {
                          _selFolderIds.add(sub.id);
                        }
                      })
                    : () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                FolderDetailScreen(box: _box, folder: sub),
                          ),
                        );
                        setState(() {});
                        _save();
                      },
                onLongPress: _selectMode
                    ? null
                    : () => setState(() {
                        _selectMode = true;
                        _selFolderIds.add(sub.id);
                      }),
                leading: _selectMode
                    ? Icon(
                        _selFolderIds.contains(sub.id)
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: _selFolderIds.contains(sub.id)
                            ? kAccent
                            : context.dim,
                      )
                    : const Icon(Icons.folder_rounded, size: 20, color: kAmber),
                title: Text(
                  sub.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${sub.items.length} item${sub.items.length == 1 ? '' : 's'}',
                  style: TextStyle(fontSize: 11, color: context.slate),
                ),
                trailing: _selectMode
                    ? null
                    : Icon(Icons.chevron_right, size: 16, color: context.dim),
              ),
            ),
          ),
        );
      }
    }

    final orderedTypes = [
      ...typeOrder.where(grouped.containsKey),
      ...grouped.keys.where((t) => !typeOrder.contains(t)),
    ];
    for (final type in orderedTypes) {
      final items = grouped[type]!;
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6, top: 4),
          child: Text(
            typeLabels[type] ?? type,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _colorFor(type),
              letterSpacing: 0.4,
            ),
          ),
        ),
      );
      for (final item in items) {
        children.add(
          Dismissible(
            key: ValueKey('${item.type}-${item.itemId}'),
            direction: _selectMode
                ? DismissDirection.none
                : DismissDirection.endToStart,
            confirmDismiss: (_) => showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text(
                  'Remove item?',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kRed),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ).then((v) => v ?? false),
            onDismissed: (_) => _removeItem(item),
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                color: kRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: kRed),
            ),
            child: () {
              final preview = _previewFor(item);
              final iSel = _selItemKeys.contains(_ik(item));
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: _selectMode
                      ? () => setState(() {
                          final k = _ik(item);
                          if (_selItemKeys.contains(k)) {
                            _selItemKeys.remove(k);
                          } else {
                            _selItemKeys.add(k);
                          }
                        })
                      : () => _onTapItem(item),
                  onLongPress: _selectMode
                      ? null
                      : () => setState(() {
                          _selectMode = true;
                          _selItemKeys.add(_ik(item));
                        }),
                  leading: _selectMode
                      ? Icon(
                          iSel
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: iSel ? kAccent : context.dim,
                        )
                      : Icon(
                          _iconFor(item.type),
                          size: 20,
                          color: _colorFor(item.type),
                        ),
                  title: Text(
                    _labelFor(item),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: preview != null
                      ? Text(
                          preview,
                          style: TextStyle(fontSize: 11, color: context.slate),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        )
                      : null,
                  trailing: _selectMode
                      ? null
                      : Icon(Icons.chevron_right, size: 16, color: context.dim),
                ),
              );
            }(),
          ),
        );
      }
    }

    return ListView(padding: const EdgeInsets.all(16), children: children);
  }

  String? _previewFor(BoxItem item) {
    switch (item.type) {
      case 'bookmark':
        final b = _bookmarks.where((x) => x.id == item.itemId).firstOrNull;
        if (b == null) return null;
        return b.desc.isNotEmpty ? b.desc : b.url;
      case 'repo':
        final r = _repos.where((x) => x.id == item.itemId).firstOrNull;
        if (r == null) return null;
        if (r.desc.isNotEmpty) return r.desc;
        return r.lang.isNotEmpty ? r.lang : null;
      case 'note':
        final c =
            _notes
                .where((x) => x.id == item.itemId)
                .firstOrNull
                ?.content
                .trim() ??
            '';
        return c.isNotEmpty ? c : null;
      default:
        return null;
    }
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'bookmark':
        return Icons.bookmark_rounded;
      case 'note':
        return Icons.edit_note_rounded;
      case 'repo':
        return Icons.grid_view_rounded;
      case 'snippet':
        return Icons.code_rounded;
      default:
        return Icons.link_rounded;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'bookmark':
        return kAccent;
      case 'note':
        return kGreen;
      case 'repo':
        return const Color(0xFF7C3AED);
      case 'snippet':
        return kAmber;
      default:
        return kSlate;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _selectMode
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: _cancelSelect,
              ),
              title: Text('$_selCount selected'),
              actions: [
                if (_hasSelection)
                  IconButton(
                    icon: const Icon(Icons.drive_file_move_rounded),
                    onPressed: _openMovePicker,
                    tooltip: 'Move',
                  ),
              ],
            )
          : AppBar(
              title: Text(_folder.name),
              leading: const BackButton(),
              actions: [
                IconButton(
                  icon: const Icon(Icons.create_new_folder_outlined, size: 20),
                  onPressed: _createSubfolder,
                  tooltip: 'New subfolder',
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: _renameFolder,
                ),
              ],
            ),
      floatingActionButton: _selectMode
          ? null
          : PressBounce(
              child: FloatingActionButton.small(
                heroTag: null,
                onPressed: _addItems,
                child: const Icon(Icons.add_rounded),
              ),
            ),
      body: DevVaultWatermark(child: _buildBody()),
    );
  }
}

// ── Snippet Sheet ─────────────────────────────────────────────────────────────

class _SnippetSheet extends StatelessWidget {
  final Snippet snippet;
  const _SnippetSheet({required this.snippet});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        20,
        16,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  snippet.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: kAccentLight,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: kAccentMid),
                ),
                child: Text(
                  snippet.language,
                  style: const TextStyle(
                    fontSize: 10,
                    color: kAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: Icon(Icons.copy, size: 16, color: context.dim),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: snippet.code));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Copied!'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.codeBlock,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: context.border),
            ),
            child: Text.rich(
              highlightCode(snippet.language, snippet.code),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                height: 1.7,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Move Picker Page ──────────────────────────────────────────────────────────

class MovePickerPage extends StatefulWidget {
  final Set<String> excludeFolderIds;
  const MovePickerPage({super.key, required this.excludeFolderIds});
  @override
  State<MovePickerPage> createState() => _MovePickerPageState();
}

class _MovePickerPageState extends State<MovePickerPage> {
  late List<Box> _boxes;
  Box? _box;
  final _stack = <BoxFolder>[];

  @override
  void initState() {
    super.initState();
    _boxes = Get.find<BoxController>().boxes.toList();
  }

  List<BoxFolder> get _visible =>
      (_stack.isEmpty ? _box?.folders : _stack.last.subfolders)
          ?.where((f) => !widget.excludeFolderIds.contains(f.id))
          .toList() ??
      [];

  void _back() {
    if (_stack.isNotEmpty) {
      setState(() => _stack.removeLast());
    } else if (_box != null) {
      setState(() {
        _box = null;
        _stack.clear();
      });
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final folders = _visible;
    final crumbs = _box == null
        ? 'Move to'
        : [_box!.name, ..._stack.map((f) => f.name)].join(' › ');
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _back),
        title: Text(
          crumbs,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15),
        ),
        actions: [
          if (_box != null)
            TextButton(
              onPressed: () => Navigator.pop(context, (
                _box!,
                _stack.isEmpty ? null : _stack.last,
              )),
              child: const Text('Move here', style: TextStyle(color: kAccent)),
            ),
        ],
      ),
      body: DevVaultWatermark(
        child: _box == null
            ? ListView.builder(
                itemCount: _boxes.length,
                itemBuilder: (_, i) => ListTile(
                  leading: const Icon(Icons.folder_copy_rounded, color: kAmber),
                  title: Text(_boxes[i].name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() {
                    _box = _boxes[i];
                    _stack.clear();
                  }),
                ),
              )
            : folders.isEmpty
            ? Center(
                child: Text(
                  'No folders here',
                  style: TextStyle(color: context.slate),
                ),
              )
            : ListView.builder(
                itemCount: folders.length,
                itemBuilder: (_, i) => ListTile(
                  leading: const Icon(Icons.folder_rounded, color: kAmber),
                  title: Text(folders[i].name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() => _stack.add(folders[i])),
                ),
              ),
      ),
    );
  }
}
