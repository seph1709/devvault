import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:syntax_highlight/syntax_highlight.dart';
import 'data.dart';
import 'syntax.dart';
import 'app_colors.dart';
import 'controllers/settings_controller.dart';
import 'controllers/repos_controller.dart';
import 'controllers/bookmarks_controller.dart';
import 'controllers/notes_controller.dart';
import 'controllers/snippets_controller.dart';
import 'controllers/box_controller.dart';
import 'controllers/roadmap_controller.dart';
import 'pages/repos.dart';
import 'pages/bookmarks.dart';
import 'pages/notes.dart';
import 'pages/snippets.dart';
import 'pages/box.dart';
import 'anim.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Storage.init();

  Get.put(SettingsController());
  Get.put(ReposController());
  Get.put(BookmarksController());
  Get.put(NotesController());
  Get.put(SnippetsController());
  Get.put(BoxController());
  Get.put(RoadmapController());

  await Highlighter.initialize(['dart','python','javascript','typescript','rust','go','java','swift','kotlin','css','json','yaml','sql']);
  syntaxTheme = await HighlighterTheme.loadLightTheme();
  runApp(const DevVaultApp());
}

class _BounceTransition extends PageTransitionsBuilder {
  const _BounceTransition();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
      Animation<double> animation, Animation<double> secondary, Widget child) {
    final slide = Tween(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutBack));
    final fade = CurvedAnimation(parent: animation, curve: Curves.easeOut);
    return FadeTransition(opacity: fade, child: SlideTransition(position: slide, child: child));
  }
}

// ── Font packs ────────────────────────────────────────────────────────────────

typedef _TitleFn = TextStyle Function(double, FontWeight, {double? letterSpacing, Color? color});
typedef _BodyFn  = TextStyle Function(double, {Color? color, double? height});

class _FontPack {
  final String key, label;
  final TextTheme Function() bodyThemeFn;
  final _TitleFn titleFn;
  final _BodyFn  bodyFn;
  const _FontPack(this.key, this.label, this.bodyThemeFn, this.titleFn, this.bodyFn);
}

final _fontPacks = <_FontPack>[
  _FontPack('default', 'Default', GoogleFonts.balsamiqSansTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.fredoka(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.balsamiqSans(fontSize: sz, color: color, height: height)),
  _FontPack('inter', 'Inter', GoogleFonts.interTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.inter(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.inter(fontSize: sz, color: color, height: height)),
  _FontPack('lora', 'Lora', GoogleFonts.loraTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.lora(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.lora(fontSize: sz, color: color, height: height)),
  _FontPack('merriweather', 'Merriweather', GoogleFonts.merriweatherTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.merriweather(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.merriweather(fontSize: sz, color: color, height: height)),
  _FontPack('poppins', 'Poppins', GoogleFonts.poppinsTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.poppins(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.poppins(fontSize: sz, color: color, height: height)),
  _FontPack('lato', 'Lato', GoogleFonts.latoTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.lato(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.lato(fontSize: sz, color: color, height: height)),
  _FontPack('nunito', 'Nunito', GoogleFonts.nunitoTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.nunito(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.nunito(fontSize: sz, color: color, height: height)),
  _FontPack('jetbrains', 'JetBrains Mono', GoogleFonts.jetBrainsMonoTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.jetBrainsMono(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.jetBrainsMono(fontSize: sz, color: color, height: height)),
  _FontPack('fira_code', 'Fira Code', GoogleFonts.firaCodeTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.firaCode(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.firaCode(fontSize: sz, color: color, height: height)),
  _FontPack('source_code', 'Source Code Pro', GoogleFonts.sourceCodeProTextTheme,
    (sz, w, {letterSpacing, color}) => GoogleFonts.sourceCodePro(fontSize: sz, fontWeight: w, letterSpacing: letterSpacing, color: color),
    (sz, {color, height}) => GoogleFonts.sourceCodePro(fontSize: sz, color: color, height: height)),
];

ThemeData _buildTheme(String fontKey) {
  final pack = _fontPacks.firstWhere((p) => p.key == fontKey, orElse: () => _fontPacks.first);
  final body = pack.bodyThemeFn();
  final t    = pack.titleFn;
  final b    = pack.bodyFn;
  final scheme = ColorScheme.fromSeed(seedColor: kAccent);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    textTheme: body.copyWith(
      bodyLarge:   body.bodyLarge?.copyWith(fontSize: 14),
      bodyMedium:  body.bodyMedium?.copyWith(fontSize: 13),
      bodySmall:   body.bodySmall?.copyWith(fontSize: 12),
      titleLarge:  t(17, FontWeight.w600, letterSpacing: -0.2),
      titleMedium: t(15, FontWeight.w600),
      titleSmall:  t(13, FontWeight.w500),
      labelLarge:  t(13, FontWeight.w500),
      labelSmall:  body.labelSmall?.copyWith(fontSize: 10, letterSpacing: 0.4),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: kText,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: t(18, FontWeight.w600, color: kText),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: kBorder),
      ),
    ),
    chipTheme: const ChipThemeData(
      showCheckmark: false,
      side: BorderSide(color: kBorder),
      backgroundColor: Colors.white,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kAccent,
        foregroundColor: Colors.white,
        textStyle: t(14, FontWeight.w500),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: kBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: kBorder)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: kAccent, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: kRed)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: kRed, width: 1.5)),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      labelStyle: b(13, color: kSlate),
      hintStyle:  b(13, color: kDim),
      floatingLabelStyle: const TextStyle(fontSize: 13, color: kAccent),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: kAccent, selectionColor: kAccentMid, selectionHandleColor: kAccent),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      titleTextStyle: t(16, FontWeight.w600, color: kText),
      contentTextStyle: b(13, color: kSlate, height: 1.5),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: kAccent, foregroundColor: Colors.white),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: kText,
      contentTextStyle: b(13, color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    dividerTheme: const DividerThemeData(color: kBorder),
    listTileTheme: ListTileThemeData(
      titleTextStyle: t(14, FontWeight.w500, color: kText),
      subtitleTextStyle: b(12, color: kSlate),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _BounceTransition(),
        TargetPlatform.iOS: _BounceTransition(),
      },
    ),
  );
}

// ── App ───────────────────────────────────────────────────────────────────────

class DevVaultApp extends StatelessWidget {
  const DevVaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetX<SettingsController>(
      builder: (s) => GetMaterialApp(
        title: 'DevVault',
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(s.fontKey.value),
        home: const HomeScreen(),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _idx = 0;

  static const _pages = [
    ReposPage(), BookmarksPage(), NotesPage(), SnippetsPage(), BoxPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 0,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      ),
      body: IndexedStack(index: _idx, children: _pages),
      bottomNavigationBar: BouncyNavBar(
        selectedIndex: _idx,
        onChanged: (i) => setState(() => _idx = i),
      ),
    );
  }
}
