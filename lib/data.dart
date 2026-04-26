import 'dart:convert';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

// ── Models ────────────────────────────────────────────────────────────────────

class Repo {
  String id, name, desc, lang, category, htmlUrl, homepage, license;
  int stars, forks;
  List<String> topics;
  Repo({
    required this.id, required this.name,
    this.desc = '', this.lang = '', this.category = 'frontend',
    this.stars = 0, this.forks = 0,
    this.htmlUrl = '', this.homepage = '', this.license = '',
    List<String>? topics,
  }) : topics = topics ?? [];
  factory Repo.fromJson(Map j) => Repo(
    id: j['id'], name: j['name'], desc: j['desc'] ?? '',
    lang: j['lang'] ?? '', category: j['cat'] ?? 'frontend',
    stars: j['stars'] ?? 0, forks: j['forks'] ?? 0,
    htmlUrl: j['url'] ?? '', homepage: j['home'] ?? '', license: j['lic'] ?? '',
    topics: List<String>.from(j['topics'] ?? []),
  );
  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'desc': desc, 'lang': lang, 'cat': category,
    'stars': stars, 'forks': forks, 'url': htmlUrl, 'home': homepage,
    'lic': license, 'topics': topics,
  };
}

class Bookmark {
  String id, url, title, desc, category;
  List<String> tags;
  Bookmark({required this.id, required this.url, this.title = '', this.desc = '', this.category = 'general', List<String>? tags}) : tags = tags ?? [];
  factory Bookmark.fromJson(Map j) => Bookmark(id: j['id'], url: j['url'] ?? '', title: j['title'] ?? '', desc: j['desc'] ?? '', category: j['cat'] ?? 'general', tags: List<String>.from(j['tags'] ?? []));
  Map<String, dynamic> toJson() => {'id': id, 'url': url, 'title': title, 'desc': desc, 'cat': category, 'tags': tags};
}

class Note {
  String id, title, content, tags, date;
  String? repoId;
  Note({required this.id, required this.title, this.content = '', this.tags = '', required this.date, this.repoId});
  factory Note.fromJson(Map j) => Note(id: j['id'], title: j['title'], content: j['content'] ?? '', tags: j['tags'] ?? '', date: j['date'] ?? '', repoId: j['repoId']);
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'content': content, 'tags': tags, 'date': date, if (repoId != null) 'repoId': repoId};
}

class Snippet {
  String id, title, language, code;
  Snippet({required this.id, required this.title, this.language = 'Dart', this.code = ''});
  factory Snippet.fromJson(Map j) => Snippet(id: j['id'], title: j['title'], language: j['lang'] ?? 'Dart', code: j['code'] ?? '');
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'lang': language, 'code': code};
}

class BoxItem {
  String type; // 'bookmark' | 'note' | 'repo' | 'snippet'
  String itemId;
  BoxItem({required this.type, required this.itemId});
  factory BoxItem.fromJson(Map j) => BoxItem(type: j['type'], itemId: j['id']);
  Map<String, dynamic> toJson() => {'type': type, 'id': itemId};
}

class BoxFolder {
  String id, name;
  List<BoxItem> items;
  List<BoxFolder> subfolders;
  BoxFolder({required this.id, required this.name, List<BoxItem>? items, List<BoxFolder>? subfolders})
    : items = items ?? [], subfolders = subfolders ?? [];
  factory BoxFolder.fromJson(Map j) => BoxFolder(
    id: j['id'], name: j['name'],
    items: (j['items'] as List? ?? []).map((e) => BoxItem.fromJson(e as Map)).toList(),
    subfolders: (j['sub'] as List? ?? []).map((e) => BoxFolder.fromJson(e as Map)).toList(),
  );
  Map<String, dynamic> toJson() => {
    'id': id, 'name': name,
    'items': items.map((e) => e.toJson()).toList(),
    'sub': subfolders.map((e) => e.toJson()).toList(),
  };
}

class Box {
  String id, name, description;
  List<BoxItem> items;
  List<BoxFolder> folders;
  Box({required this.id, required this.name, this.description = '', List<BoxItem>? items, List<BoxFolder>? folders})
    : items = items ?? [], folders = folders ?? [];
  factory Box.fromJson(Map j) => Box(
    id: j['id'], name: j['name'], description: j['desc'] ?? '',
    items: (j['items'] as List? ?? []).map((e) => BoxItem.fromJson(e as Map)).toList(),
    folders: (j['folders'] as List? ?? []).map((e) => BoxFolder.fromJson(e as Map)).toList(),
  );
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'desc': description, 'items': items.map((e) => e.toJson()).toList(), 'folders': folders.map((e) => e.toJson()).toList()};
}

class RoadmapStep {
  String id, title;
  bool done;
  List<BoxItem> items;
  RoadmapStep({required this.id, required this.title, this.done = false, List<BoxItem>? items}) : items = items ?? [];
  factory RoadmapStep.fromJson(Map j) => RoadmapStep(
    id: j['id'], title: j['title'], done: j['done'] ?? false,
    items: (j['items'] as List? ?? []).map((e) => BoxItem.fromJson(e as Map)).toList(),
  );
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'done': done, 'items': items.map((e) => e.toJson()).toList()};
}

class Roadmap {
  String id, title, desc;
  List<RoadmapStep> steps;
  Roadmap({required this.id, required this.title, this.desc = '', List<RoadmapStep>? steps}) : steps = steps ?? [];
  factory Roadmap.fromJson(Map j) => Roadmap(
    id: j['id'], title: j['title'], desc: j['desc'] ?? '',
    steps: (j['steps'] as List? ?? []).map((e) => RoadmapStep.fromJson(e as Map)).toList(),
  );
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'desc': desc, 'steps': steps.map((e) => e.toJson()).toList()};
}

// ── Storage ───────────────────────────────────────────────────────────────────

class Storage {
  static late SharedPreferences _p;
  static Future<void> init() async => _p = await SharedPreferences.getInstance();

  static List<T> _load<T>(String key, T Function(Map) fn) {
    final s = _p.getString(key);
    if (s == null) return [];
    return (jsonDecode(s) as List).map((e) => fn(e as Map)).toList();
  }

  static Future<void> _save(String key, List<Map<String, dynamic>> items) =>
      _p.setString(key, jsonEncode(items));

  static List<Repo> getRepos() => _load('repos', Repo.fromJson);
  static Future<void> saveRepos(List<Repo> v) => _save('repos', v.map((e) => e.toJson()).toList());

  static List<Bookmark> getBookmarks() => _load('bm', Bookmark.fromJson);
  static Future<void> saveBookmarks(List<Bookmark> v) => _save('bm', v.map((e) => e.toJson()).toList());

  static List<Note> getNotes() => _load('notes', Note.fromJson);
  static Future<void> saveNotes(List<Note> v) => _save('notes', v.map((e) => e.toJson()).toList());

  static List<Snippet> getSnippets() => _load('snips', Snippet.fromJson);
  static Future<void> saveSnippets(List<Snippet> v) => _save('snips', v.map((e) => e.toJson()).toList());

  static List<Box> getBoxes() => _load('boxes', Box.fromJson);
  static Future<void> saveBoxes(List<Box> v) => _save('boxes', v.map((e) => e.toJson()).toList());

  static List<Roadmap> getRoadmaps() => _load('roadmaps', Roadmap.fromJson);
  static Future<void> saveRoadmaps(List<Roadmap> v) => _save('roadmaps', v.map((e) => e.toJson()).toList());

  static Future<void> removeFromBoxes(String type, String itemId) async {
    final boxes = getBoxes();
    void removeFromFolder(BoxFolder f) {
      f.items.removeWhere((i) => i.type == type && i.itemId == itemId);
      for (final sub in f.subfolders) { removeFromFolder(sub); }
    }
    for (final b in boxes) {
      b.items.removeWhere((i) => i.type == type && i.itemId == itemId);
      for (final f in b.folders) { removeFromFolder(f); }
    }
    await saveBoxes(boxes);
  }

  static List<String> getRepoCats() {
    final s = _p.getString('repo_cats');
    if (s == null) return [];
    return List<String>.from(jsonDecode(s) as List);
  }
  static Future<void> saveRepoCats(List<String> v) => _p.setString('repo_cats', jsonEncode(v));

  static String? getStarredUser() => _p.getString('starred_user');
  static Future<void> saveStarredUser(String v) => _p.setString('starred_user', v);

  static Set<String> getKnownStarredIds() {
    final s = _p.getString('starred_ids');
    if (s == null) return {};
    return Set<String>.from(jsonDecode(s) as List);
  }
  static Future<void> saveKnownStarredIds(Set<String> v) =>
      _p.setString('starred_ids', jsonEncode(v.toList()));

  static String getFont() => _p.getString('font') ?? 'nunito';
  static bool   getWatermark() => _p.getBool('watermark') ?? false;
  static Future<void> saveWatermark(bool v) => _p.setBool('watermark', v);
  static Future<void> saveFont(String v) => _p.setString('font', v);

  static bool isSeeded(String key) => _p.getBool('_s_$key') ?? false;
  static Future<void> markSeeded(String key) => _p.setBool('_s_$key', true);

  static bool getStarredSyncIgnored() => _p.getBool('starred_ignore') ?? false;
  static Future<void> setStarredSyncIgnored(bool v) => _p.setBool('starred_ignore', v);

  static ThemeMode getThemeMode() {
    switch (_p.getString('theme')) {
      case 'dark': return ThemeMode.dark;
      case 'light': return ThemeMode.light;
      default: return ThemeMode.system;
    }
  }
  static Future<void> saveThemeMode(ThemeMode m) => _p.setString('theme', m == ThemeMode.dark ? 'dark' : m == ThemeMode.light ? 'light' : 'system');

  static Map<String, dynamic> exportVault() => {
    'repos': getRepos().map((e) => e.toJson()).toList(),
    'bookmarks': getBookmarks().map((e) => e.toJson()).toList(),
    'notes': getNotes().map((e) => e.toJson()).toList(),
    'snippets': getSnippets().map((e) => e.toJson()).toList(),
    'boxes': getBoxes().map((e) => e.toJson()).toList(),
    'roadmaps': getRoadmaps().map((e) => e.toJson()).toList(),
    'exported': DateTime.now().toIso8601String(),
  };

  static Future<void> importVault(Map<String, dynamic> v) async {
    if (v['repos'] != null) await saveRepos((v['repos'] as List).map((e) => Repo.fromJson(e as Map)).toList());
    if (v['bookmarks'] != null) await saveBookmarks((v['bookmarks'] as List).map((e) => Bookmark.fromJson(e as Map)).toList());
    if (v['notes'] != null) await saveNotes((v['notes'] as List).map((e) => Note.fromJson(e as Map)).toList());
    if (v['snippets'] != null) await saveSnippets((v['snippets'] as List).map((e) => Snippet.fromJson(e as Map)).toList());
    if (v['boxes'] != null) await saveBoxes((v['boxes'] as List).map((e) => Box.fromJson(e as Map)).toList());
    if (v['roadmaps'] != null) await saveRoadmaps((v['roadmaps'] as List).map((e) => Roadmap.fromJson(e as Map)).toList());
  }
}
