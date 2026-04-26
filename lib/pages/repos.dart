import 'dart:convert';
import 'dart:io';
import '../anim.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../data.dart';
import '../app_colors.dart';
import '../watermark.dart';
import '../controllers/repos_controller.dart';
import '../controllers/settings_controller.dart';
import 'search.dart';

// ── GitHub API ────────────────────────────────────────────────────────────────

class _GH {
  static const _headers = {'Accept': 'application/vnd.github.v3+json'};
  static final _client = http.Client();

  static String _slug(String input) {
    final s = input.trim().replaceAll(
      RegExp(r'https?://(www\.)?github\.com/'),
      '',
    );
    return s.endsWith('/') ? s.substring(0, s.length - 1) : s;
  }

  static Future<Repo?> fetchRepo(String input) async {
    try {
      final r = await _client
          .get(
            Uri.parse('https://api.github.com/repos/${_slug(input)}'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      return _parse(jsonDecode(r.body));
    } catch (_) {
      return null;
    }
  }

  static Future<List<Repo>> fetchStarred(String username) async {
    try {
      final r = await _client
          .get(
            Uri.parse(
              'https://api.github.com/users/$username/starred?per_page=50',
            ),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return [];
      return (jsonDecode(r.body) as List).map((e) => _parse(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<String?> fetchReadme(String fullName) async {
    try {
      final r = await _client
          .get(
            Uri.parse('https://api.github.com/repos/$fullName/readme'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final encoded = (jsonDecode(r.body)['content'] as String).replaceAll(
        '\n',
        '',
      );
      return utf8.decode(base64Decode(encoded));
    } catch (_) {
      return null;
    }
  }

  static Repo _parse(Map j) => Repo(
    id: j['id'].toString(),
    name: j['full_name'] ?? '',
    desc: (j['description'] as String?) ?? '',
    lang: (j['language'] as String?) ?? '',
    category: _cat((j['language'] as String?) ?? ''),
    stars: (j['stargazers_count'] as int?) ?? 0,
    forks: (j['forks_count'] as int?) ?? 0,
    htmlUrl: (j['html_url'] as String?) ?? '',
    homepage: (j['homepage'] as String?) ?? '',
    license: (j['license'] as Map?)?['name'] as String? ?? '',
    topics: List<String>.from((j['topics'] as List?) ?? []),
  );

  static String _cat(String l) {
    const f = {
      'TypeScript',
      'JavaScript',
      'CSS',
      'HTML',
      'Vue',
      'Svelte',
      'SCSS',
    };
    const b = {
      'Python',
      'Rust',
      'Go',
      'Java',
      'Ruby',
      'PHP',
      'Kotlin',
      'C',
      'C++',
      'C#',
      'Elixir',
      'Haskell',
      'Scala',
    };
    if (f.contains(l)) return 'frontend';
    if (b.contains(l)) return 'backend';
    return 'tools';
  }
}

// ── Repos Page ────────────────────────────────────────────────────────────────

const _builtinCatColors = {
  'frontend': Color(0xFF4F46E5),
  'backend': Color(0xFF16A34A),
  'tools': Color(0xFFF59E0B),
};

const _customCatPalette = [
  Color(0xFFDB2777),
  Color(0xFF0891B2),
  Color(0xFF7C3AED),
  Color(0xFFD97706),
  Color(0xFF059669),
  Color(0xFFDC2626),
];

Color _catColor(String cat, List<String> customCats) {
  if (_builtinCatColors.containsKey(cat)) return _builtinCatColors[cat]!;
  final idx = customCats.indexOf(cat);
  return _customCatPalette[idx % _customCatPalette.length];
}

class ReposPage extends StatefulWidget {
  const ReposPage({super.key});
  @override
  State<ReposPage> createState() => _ReposPageState();
}

class _ReposPageState extends State<ReposPage> {
  final _ctrl = Get.find<ReposController>();
  String _filter = 'all';
  final Set<String> _selecting = {};
  static const _builtinCats = ['all', 'frontend', 'backend', 'tools'];

  List<String> get _cats => [..._builtinCats, ..._ctrl.customCats];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkStarredSync());
  }

  List<Repo> get _filtered => _filter == 'all'
      ? _ctrl.repos.toList()
      : _ctrl.repos.where((r) => r.category == _filter).toList();

  String _fmt(int s) => s >= 1000
      ? '${(s / 1000).toStringAsFixed(1).replaceAll('.0', '')}k'
      : '$s';

  bool _alreadySaved(String id) => _ctrl.repos.any((r) => r.id == id);

  void _upsert(Repo r) => _ctrl.upsert(r);

  void _delete(Repo r) => _ctrl.delete(r);

  Future<void> _checkStarredSync() async {
    if (Storage.getStarredSyncIgnored()) return;
    final user = Storage.getStarredUser();
    if (user == null || user.isEmpty) return;
    final known = Storage.getKnownStarredIds();
    if (known.isEmpty) return;
    final fetched = await _GH.fetchStarred(user);
    if (!mounted) return;
    final newRepos = fetched.where((r) => !known.contains(r.id)).toList();
    if (newRepos.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'New Starred Repos',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Text(
          '$user has ${newRepos.length} new starred repo${newRepos.length > 1 ? 's' : ''}. Sync them to your library?',
          style: const TextStyle(fontSize: 13),
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            onPressed: () {
              Storage.setStarredSyncIgnored(true);
              Navigator.pop(ctx);
            },
            child: const Text(
              "Don't ask again",
              style: TextStyle(color: kSlate, fontSize: 12),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Ignore'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  for (final r in newRepos) _upsert(r);
                  final updatedIds = known..addAll(newRepos.map((r) => r.id));
                  Storage.saveKnownStarredIds(updatedIds);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${newRepos.length} repo${newRepos.length > 1 ? 's' : ''} synced',
                      ),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                child: const Text('Sync'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAddCategory() {
    final ctrl = TextEditingController();
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, ss) => AlertDialog(
          title: const Text(
            'New Category',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'e.g. Mobile, DevOps…',
              errorText: error,
              isDense: true,
            ),
            onSubmitted: (_) => _saveCategory(ctrl, ss, ctx),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => _saveCategory(ctrl, ss, ctx),
              child: const Text('Add', style: TextStyle(color: kAccent)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteCategory(String cat) {
    final count = _ctrl.repos.where((r) => r.category == cat).length;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Category?',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Text(
          count > 0
              ? 'This will also delete $count repo${count > 1 ? 's' : ''} under "${cat[0].toUpperCase()}${cat.substring(1)}".'
              : 'Delete "${cat[0].toUpperCase()}${cat.substring(1)}"?',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final toDelete = _ctrl.repos.where((r) => r.category == cat).toList();
              for (final r in toDelete) _ctrl.delete(r);
              final newCats = _ctrl.customCats.toList()..remove(cat);
              _ctrl.saveCustomCats(newCats);
              if (_filter == cat) setState(() => _filter = 'all');
              Navigator.pop(ctx);
            },
            child: const Text('Delete', style: TextStyle(color: kRed)),
          ),
        ],
      ),
    );
  }

  void _saveCategory(
    TextEditingController ctrl,
    StateSetter ss,
    BuildContext ctx,
  ) {
    final name = ctrl.text.trim().toLowerCase();
    if (name.isEmpty) return;
    if (_cats.contains(name)) {
      ss(() {});
      return;
    }
    _ctrl.saveCustomCats([..._ctrl.customCats, name]);
    Navigator.pop(ctx);
  }

  Future<void> _exportVault() async {
    final data = jsonEncode(Storage.exportVault());
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/devvault_backup.json');
    await file.writeAsString(data);
    await Share.shareXFiles([
      XFile(file.path, mimeType: 'application/json'),
    ], subject: 'DevVault Backup');
  }

  Future<void> _importVault(BuildContext ctx) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    try {
      final raw = String.fromCharCodes(result.files.first.bytes ?? []);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      await Storage.importVault(map);
      if (!ctx.mounted) return;
      _ctrl.repos.assignAll(Storage.getRepos());
      _ctrl.customCats.assignAll(Storage.getRepoCats());
      ScaffoldMessenger.of(ctx).showSnackBar(
        const SnackBar(
          content: Text('Vault imported successfully'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (_) {
      if (!ctx.mounted) return;
      ScaffoldMessenger.of(ctx).showSnackBar(
        const SnackBar(
          content: Text('Invalid backup file'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _showAbout() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: kAccentLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Image.asset(
                      'assets/images/icon.png',
                      width: 24,
                      height: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DevVault',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
                        Text(
                          'Your personal developer knowledge base.',
                          style: TextStyle(fontSize: 12, color: kSlate),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(height: 1),
              const SizedBox(height: 16),
              const Text(
                'VAULT',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: kDim,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _exportVault,
                      icon: const Icon(Icons.upload_rounded, size: 16),
                      label: const Text(
                        'Export Backup',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _importVault(context);
                      },
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text(
                        'Import Backup',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
              const Text(
                'APPEARANCE',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: kDim,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),
              GetX<SettingsController>(
                builder: (s) => Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: fontOptions.map((opt) {
                    final selected = s.fontKey.value == opt.$1;
                    return ChoiceChip(
                      label: Text(opt.$2, style: const TextStyle(fontSize: 12)),
                      selected: selected,
                      selectedColor: kAccentLight,
                      labelStyle: TextStyle(
                        color: selected ? kAccent : kText,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                      ),
                      onSelected: (_) => s.setFont(opt.$1),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              GetX<SettingsController>(
                builder: (s) => Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Watermark', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                          Text('Show DevVault stamp on screens', style: TextStyle(fontSize: 11, color: kSlate)),
                        ],
                      ),
                    ),
                    Switch(
                      value: s.watermark.value,
                      onChanged: (v) => s.setWatermark(v),
                      activeThumbColor: kAccent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
              const Text(
                'DEVELOPER',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: kDim,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => launchUrl(
                  Uri.parse('https://github.com/seph1709'),
                  mode: LaunchMode.externalApplication,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: ctx.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ctx.border),
                  ),
                  child: Row(
                    children: [
                      ClipOval(
                        child: Image.network(
                          'https://github.com/seph1709.png?size=60',
                          width: 32,
                          height: 32,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const CircleAvatar(
                            radius: 16,
                            backgroundColor: kAccentLight,
                            child: Icon(Icons.person, size: 16, color: kAccent),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'seph1709',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'github.com/seph1709',
                              style: TextStyle(fontSize: 11, color: kAccent),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.open_in_new_rounded, size: 16, color: ctx.dim),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Center(
                child: Text(
                  'v1.0.0',
                  style: TextStyle(fontSize: 11, color: kDim),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDetail(Repo r) async {
    final updated = await Navigator.push<Repo>(
      context,
      MaterialPageRoute(
        builder: (_) => RepoDetailScreen(repo: r, customCats: _ctrl.customCats.toList()),
      ),
    );
    if (updated != null) _upsert(updated);
  }

  void _showAddOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add Repository',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 14),
              _OptionTile(
                icon: Icons.link_rounded,
                title: 'By GitHub URL',
                sub: 'Paste a github.com/user/repo link',
                onTap: () {
                  Navigator.pop(ctx);
                  _showUrlSheet();
                },
              ),
              const SizedBox(height: 8),
              _OptionTile(
                icon: Icons.star_rounded,
                title: 'Browse Starred Repos',
                sub: 'Pick from any GitHub user\'s stars',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _StarredScreen(
                        onAdd: _upsert,
                        savedIds: _ctrl.repos.map((r) => r.id).toSet(),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _showUrlSheet() {
    final ctrl = TextEditingController();
    String? error;
    bool loading = false;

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
              const Text(
                'Add by GitHub URL',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                autofocus: true,
                style: const TextStyle(fontSize: 13),
                decoration: fieldDecor(
                  'github.com/user/repo or full URL',
                ).copyWith(errorText: error),
                onSubmitted: (_) => _doFetch(
                  ctrl,
                  ss,
                  ctx,
                  () => ss(() => loading = true),
                  (e) => ss(() {
                    error = e;
                    loading = false;
                  }),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: loading
                      ? null
                      : () => _doFetch(
                          ctrl,
                          ss,
                          ctx,
                          () => ss(() => loading = true),
                          (e) => ss(() {
                            error = e;
                            loading = false;
                          }),
                        ),
                  child: loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Fetch & Add'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _doFetch(
    TextEditingController ctrl,
    StateSetter ss,
    BuildContext ctx,
    VoidCallback start,
    void Function(String?) onErr,
  ) async {
    if (ctrl.text.trim().isEmpty) return;
    start();
    final repo = await _GH.fetchRepo(ctrl.text.trim());
    if (!ctx.mounted) return;
    if (repo == null) {
      onErr('Could not fetch repo. Check the URL.');
      return;
    }
    if (_alreadySaved(repo.id)) {
      onErr('Already in your library.');
      return;
    }
    _upsert(repo);
    Navigator.pop(ctx);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final list = _filtered;
      final customCats = _ctrl.customCats.toList();
      return Scaffold(
        backgroundColor: context.bg,
        appBar: AppBar(
          title: _selecting.isEmpty
              ? const Text('GitHub Repos')
              : Text('${_selecting.length} selected'),
          leading: _selecting.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _selecting.clear()),
                )
              : null,
          actions: _selecting.isNotEmpty
              ? [
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: kRed),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text(
                            'Remove repos?',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          content: Text(
                            'Remove ${_selecting.length} repo${_selecting.length > 1 ? 's' : ''}?',
                            style: const TextStyle(fontSize: 13),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: kRed,
                              ),
                              onPressed: () {
                                for (final id in _selecting.toList()) {
                                  final r = _ctrl.repos.firstWhere((r) => r.id == id);
                                  _delete(r);
                                }
                                setState(() => _selecting.clear());
                                Navigator.pop(ctx);
                              },
                              child: const Text('Remove'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ]
              : [
                  IconButton(
                    icon: const Icon(Icons.search_rounded),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const GlobalSearchPage()),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.info_outline_rounded),
                    onPressed: _showAbout,
                  ),
                ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(44),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  ..._cats.map((c) {
                    final on = _filter == c;
                    final isCustom = customCats.contains(c);
                    final chip = FilterChip(
                      label: Text(
                        c == 'all'
                            ? 'All'
                            : '${c[0].toUpperCase()}${c.substring(1)}',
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
                    );
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: isCustom
                          ? GestureDetector(
                              onLongPress: () => _confirmDeleteCategory(c),
                              child: chip,
                            )
                          : chip,
                    );
                  }),
                  ActionChip(
                    label: const Icon(Icons.add, size: 14, color: kDim),
                    onPressed: _showAddCategory,
                    padding: EdgeInsets.zero,
                    side: BorderSide(color: context.border),
                    backgroundColor: context.card,
                  ),
                ],
              ),
            ),
          ),
        ),
        body: DevVaultWatermark(
          child: list.isEmpty
              ? const Center(
                  child: Text(
                    'No repos yet. Tap + to add.',
                    style: TextStyle(color: kDim, fontSize: 14),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 1.15,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final r = list[i];
                    final isSelected = _selecting.contains(r.id);
                    return BounceIn(
                      index: i,
                      child: Card(
                        shape: isSelected
                            ? RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                                side: const BorderSide(color: kAccent, width: 2),
                              )
                            : null,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _selecting.isNotEmpty
                              ? () => setState(
                                  () => isSelected
                                      ? _selecting.remove(r.id)
                                      : _selecting.add(r.id),
                                )
                              : () => _openDetail(r),
                          onLongPress: () => setState(
                            () => isSelected
                                ? _selecting.remove(r.id)
                                : _selecting.add(r.id),
                          ),
                          child: Stack(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _RepoOwnerRow(r.name),
                                    const SizedBox(height: 4),
                                    Text(
                                      r.name.contains('/')
                                          ? r.name.split('/').last
                                          : r.name,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: kAccent,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Expanded(
                                      child: Text(
                                        r.desc,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: context.slate,
                                          height: 1.4,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        if (r.lang.isNotEmpty) ...[
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: _catColor(r.category, customCats),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              r.lang,
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: context.dim,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ] else
                                          const Spacer(),
                                        Text(
                                          '★ ${_fmt(r.stars)}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: context.dim,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                const Positioned(
                                  top: 6,
                                  right: 6,
                                  child: Icon(
                                    Icons.check_circle_rounded,
                                    size: 18,
                                    color: kAccent,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        floatingActionButton: _selecting.isEmpty
            ? PressBounce(
                child: FloatingActionButton.small(
                  heroTag: null,
                  onPressed: _showAddOptions,
                  child: const Icon(Icons.add_link_rounded),
                ),
              )
            : null,
      );
    });
  }
}

// ── Starred Browser ───────────────────────────────────────────────────────────

class _StarredScreen extends StatefulWidget {
  final void Function(Repo) onAdd;
  final Set<String> savedIds;
  const _StarredScreen({required this.onAdd, required this.savedIds});
  @override
  State<_StarredScreen> createState() => _StarredScreenState();
}

class _StarredScreenState extends State<_StarredScreen> {
  final _ctrl = TextEditingController();
  List<Repo> _results = [];
  final Set<String> _selected = {};
  late Set<String> _saved;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _saved = Set.from(widget.savedIds);
  }

  Future<void> _fetch() async {
    final user = _ctrl.text.trim();
    if (user.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
      _results = [];
      _selected.clear();
    });
    final repos = await _GH.fetchStarred(user);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (repos.isEmpty) {
        _error = 'No starred repos found for "$user"';
      } else {
        _results = repos;
        Storage.saveStarredUser(user);
        Storage.saveKnownStarredIds(repos.map((r) => r.id).toSet());
      }
    });
  }

  void _addSelected() {
    for (final r in _results.where((r) => _selected.contains(r.id))) {
      widget.onAdd(r);
      _saved.add(r.id);
    }
    setState(() => _selected.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Repos added to library'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  String _fmt(int s) => s >= 1000
      ? '${(s / 1000).toStringAsFixed(1).replaceAll('.0', '')}k'
      : '$s';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(
        title: const Text('Browse Starred Repos'),
        actions: [
          if (_results.isNotEmpty)
            TextButton(
              onPressed: () => setState(() {
                final unsaved = _results
                    .where((r) => !_saved.contains(r.id))
                    .map((r) => r.id)
                    .toSet();
                if (_selected.containsAll(unsaved)) {
                  _selected.clear();
                } else {
                  _selected.addAll(unsaved);
                }
              }),
              child: const Text(
                'Select All',
                style: TextStyle(
                  color: kAccent,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          if (_selected.isNotEmpty)
            TextButton(
              onPressed: _addSelected,
              child: Text(
                'Add ${_selected.length}',
                style: const TextStyle(
                  color: kAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: DevVaultWatermark(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      style: const TextStyle(fontSize: 13),
                      decoration: fieldDecor('GitHub username').copyWith(
                        prefixIcon: const Icon(Icons.person_outline, size: 18),
                      ),
                      onSubmitted: (_) => _fetch(),
                      textInputAction: TextInputAction.search,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _loading ? null : _fetch,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.search, size: 18),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: kRed, fontSize: 13),
                ),
              ),
            if (_results.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(
                  children: [
                    Text(
                      '${_results.length} starred repos',
                      style: const TextStyle(fontSize: 12, color: kDim),
                    ),
                    const Spacer(),
                    if (_selected.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(() => _selected.clear()),
                        child: const Text(
                          'Clear',
                          style: TextStyle(fontSize: 12, color: kSlate),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: _results.isEmpty && !_loading
                  ? const Center(
                      child: Text(
                        'Enter a GitHub username to browse their stars',
                        style: TextStyle(color: kDim, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                      itemCount: _results.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, i) {
                        final r = _results[i];
                        final isSaved = _saved.contains(r.id);
                        final isSelected = _selected.contains(r.id);
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: isSaved
                                ? null
                                : () => setState(
                                    () => isSelected
                                        ? _selected.remove(r.id)
                                        : _selected.add(r.id),
                                  ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 11,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          r.name,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: isSaved ? kDim : kAccent,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (r.desc.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            r.desc,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: kSlate,
                                              height: 1.4,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            if (r.lang.isNotEmpty) ...[
                                              Container(
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  color: _catColor(
                                                    r.category,
                                                    const [],
                                                  ),
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                r.lang,
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  color: kDim,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                            ],
                                            Text(
                                              '★ ${_fmt(r.stars)}',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: kDim,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  if (isSaved)
                                    const Icon(
                                      Icons.check_circle_outline,
                                      size: 20,
                                      color: kGreen,
                                    )
                                  else
                                    Icon(
                                      isSelected
                                          ? Icons.check_box_rounded
                                          : Icons.check_box_outline_blank_rounded,
                                      size: 20,
                                      color: isSelected ? kAccent : kBorder,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: _selected.isNotEmpty
          ? FloatingActionButton.extended(
              heroTag: null,
              onPressed: _addSelected,
              backgroundColor: kAccent,
              icon: const Icon(Icons.add),
              label: Text(
                'Add ${_selected.length} repo${_selected.length > 1 ? 's' : ''}',
              ),
            )
          : null,
    );
  }
}

// ── Repo Detail (tabbed: Overview + README) ───────────────────────────────────

class RepoDetailScreen extends StatefulWidget {
  final Repo repo;
  final List<String> customCats;
  const RepoDetailScreen({
    super.key,
    required this.repo,
    this.customCats = const [],
  });
  @override
  State<RepoDetailScreen> createState() => _RepoDetailScreenState();
}

class _RepoDetailScreenState extends State<RepoDetailScreen> {
  late Repo _repo;
  bool _modified = false;

  List<String> get _allCats => [
    'frontend',
    'backend',
    'tools',
    ...widget.customCats,
  ];

  @override
  void initState() {
    super.initState();
    _repo = widget.repo;
  }

  void _setCategory(String cat) => setState(() {
    _repo.category = cat;
    _modified = true;
  });

  String _fmt(int s) => s >= 1000
      ? '${(s / 1000).toStringAsFixed(1).replaceAll('.0', '')}k'
      : '$s';

  @override
  Widget build(BuildContext context) {
    final r = _repo;
    final shortName = r.name.contains('/') ? r.name.split('/').last : r.name;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: context.bg,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, _modified ? _repo : null),
          ),
          title: Text(shortName, overflow: TextOverflow.ellipsis),
          actions: [
            if (r.htmlUrl.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.open_in_browser_rounded),
                tooltip: 'Open on GitHub',
                onPressed: () => launchUrl(
                  Uri.parse(r.htmlUrl),
                  mode: LaunchMode.externalApplication,
                ),
              ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'README'),
            ],
            labelColor: kAccent,
            unselectedLabelColor: kSlate,
            indicatorColor: kAccent,
            labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
        body: DevVaultWatermark(
          child: TabBarView(
            children: [
              // ── Overview tab ──────────────────────────────────────────────
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    r.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: kAccent,
                      letterSpacing: -0.4,
                    ),
                  ),
                  if (r.desc.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      r.desc,
                      style: TextStyle(
                        fontSize: 14,
                        color: context.slate,
                        height: 1.6,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Stats
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: context.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _Stat(
                          icon: Icons.star_rounded,
                          value: _fmt(r.stars),
                          label: 'Stars',
                          color: kAmber,
                        ),
                        Container(width: 1, height: 32, color: context.border),
                        _Stat(
                          icon: Icons.call_split_rounded,
                          value: _fmt(r.forks),
                          label: 'Forks',
                          color: context.slate,
                        ),
                        if (r.lang.isNotEmpty) ...[
                          Container(
                            width: 1,
                            height: 32,
                            color: context.border,
                          ),
                          _Stat(
                            icon: Icons.circle,
                            value: r.lang,
                            label: 'Language',
                            color: _catColor(r.category, widget.customCats),
                            iconSize: 10,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Category (editable)
                  _SectionLabel('Category'),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.card,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: context.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: r.category,
                        isExpanded: true,
                        icon: const Icon(
                          Icons.unfold_more,
                          size: 18,
                          color: kDim,
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: kText,
                        ),
                        items: _allCats
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: _catColor(c, widget.customCats),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${c[0].toUpperCase()}${c.substring(1)}',
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) _setCategory(v);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Topics
                  if (r.topics.isNotEmpty) ...[
                    _SectionLabel('Topics'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: r.topics
                          .map(
                            (t) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: kAccentLight,
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: kAccentMid),
                              ),
                              child: Text(
                                t,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: kAccent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // License
                  if (r.license.isNotEmpty) ...[
                    _SectionLabel('License'),
                    _InfoRow(Icons.gavel_rounded, r.license),
                    const SizedBox(height: 10),
                  ],

                  // Homepage
                  if (r.homepage.isNotEmpty) ...[
                    _SectionLabel('Homepage'),
                    GestureDetector(
                      onTap: () => launchUrl(
                        Uri.parse(
                          r.homepage.startsWith('http')
                              ? r.homepage
                              : 'https://${r.homepage}',
                        ),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: _InfoRow(
                        Icons.language_rounded,
                        r.homepage,
                        color: kAccent,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // GitHub URL
                  if (r.htmlUrl.isNotEmpty) ...[
                    _SectionLabel('GitHub'),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => launchUrl(
                              Uri.parse(r.htmlUrl),
                              mode: LaunchMode.externalApplication,
                            ),
                            child: _InfoRow(
                              Icons.link_rounded,
                              r.htmlUrl,
                              color: kAccent,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 16, color: kDim),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: r.htmlUrl));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('URL copied'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => launchUrl(
                        Uri.parse(r.htmlUrl),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_browser_rounded),
                      label: const Text('Open on GitHub'),
                    ),
                  ],
                  const SizedBox(height: 16),
                ],
              ),

              // ── README tab ───────────────────────────────────────────────
              _ReadmeTab(repoName: r.name),
            ],
          ),
        ),
      ),
    );
  }
}

// ── README tab (lazy fetch + rendered markdown) ───────────────────────────────

class _ReadmeTab extends StatefulWidget {
  final String repoName;
  const _ReadmeTab({required this.repoName});
  @override
  State<_ReadmeTab> createState() => _ReadmeTabState();
}

class _ReadmeTabState extends State<_ReadmeTab>
    with AutomaticKeepAliveClientMixin {
  String? _content;
  bool _loading = true;
  bool _error = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final md = await _GH.fetchReadme(widget.repoName);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = md == null;
      _content = md;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading)
      return const Center(child: CircularProgressIndicator(color: kAccent));
    if (_error) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.article_outlined, size: 40, color: kDim),
            const SizedBox(height: 10),
            const Text(
              'No README found',
              style: TextStyle(color: kDim, fontSize: 14),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = false;
                });
                _load();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    return Markdown(
      data: _content!,
      selectable: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      styleSheet: MarkdownStyleSheet(
        h1: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        h2: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        h3: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        p: const TextStyle(fontSize: 13, height: 1.65),
        code: const TextStyle(
          fontSize: 11,
          fontFamily: 'monospace',
          color: kAccent,
          backgroundColor: kAccentLight,
        ),
        codeblockDecoration: BoxDecoration(
          color: context.codeBlock,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: context.border),
        ),
        blockquoteDecoration: BoxDecoration(
          color: kAmberLight,
          border: Border(left: BorderSide(color: kAmber, width: 3)),
        ),
        a: const TextStyle(
          color: kAccent,
          decoration: TextDecoration.underline,
        ),
        listBullet: TextStyle(fontSize: 13, color: context.slate),
        tableHead: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        tableBody: TextStyle(fontSize: 12, color: context.slate),
      ),
      onTapLink: (_, href, __) {
        if (href != null)
          launchUrl(Uri.parse(href), mode: LaunchMode.externalApplication);
      },
    );
  }
}

// ── Shared widgets ────────────────────────────────────────────────────────────

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  const _OptionTile({
    required this.icon,
    required this.title,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: context.border),
        borderRadius: BorderRadius.circular(10),
        color: context.card,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: kAccentLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: kAccent, size: 18),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              Text(sub, style: TextStyle(fontSize: 11, color: context.slate)),
            ],
          ),
          const Spacer(),
          Icon(Icons.chevron_right, color: context.dim, size: 18),
        ],
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value, label;
  final Color color;
  final double iconSize;
  const _Stat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    this.iconSize = 14,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize, color: color),
          const SizedBox(width: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
      const SizedBox(height: 2),
      Text(label, style: TextStyle(fontSize: 10, color: context.dim)),
    ],
  );
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: context.dim,
        letterSpacing: 0.8,
      ),
    ),
  );
}

class _RepoOwnerRow extends StatelessWidget {
  final String fullName;
  const _RepoOwnerRow(this.fullName);
  @override
  Widget build(BuildContext context) {
    final owner = fullName.contains('/') ? fullName.split('/').first : fullName;
    return Row(
      children: [
        ClipOval(
          child: Image.network(
            'https://github.com/$owner.png?size=40',
            width: 16,
            height: 16,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const CircleAvatar(
              radius: 8,
              backgroundColor: kAccentLight,
              child: Icon(Icons.person, size: 10, color: kAccent),
            ),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            owner,
            style: TextStyle(
              fontSize: 10,
              color: context.dim,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _InfoRow(this.icon, this.text, {this.color = kText});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 14, color: context.dim),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: TextStyle(fontSize: 13, color: color),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}
