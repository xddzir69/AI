import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;

const appName = 'Kotha';

const url = 'https://ydhsxmhbfhuujkeqwuel.supabase.co/functions/v1/chat';
const anonKey = 'sb_publishable_WyQLAIpx1JQR5aagkJJr5g_qTDMJllP';

// Auto-update: GitHub repo (public) jekhane Releases-e APK upload hoy
const updateRepo = 'xddzir69/AI';

Map<String, String> apiHeaders() {
  var token = anonKey;
  try {
    token = Supabase.instance.client.auth.currentSession?.accessToken ?? anonKey;
  } catch (_) {}
  return {'Content-Type': 'application/json', 'Authorization': 'Bearer $token', 'apikey': anonKey};
}

class ModelInfo {
  final String id, name, provider, desc;
  final bool paid;
  const ModelInfo(this.id, this.name, this.provider, this.paid, this.desc);
}

// Keep in sync with the PROVIDERS list in the Edge Function
const modelList = <ModelInfo>[
  ModelInfo('auto', 'Auto', 'Auto', false, 'Picks the best free model for each message (never paid)'),
  ModelInfo('openai/gpt-oss-120b', 'GPT-OSS 120B', 'Groq', false, 'Smartest free model, great for most tasks'),
  ModelInfo('openai/gpt-oss-20b', 'GPT-OSS 20B', 'Groq', false, 'Smaller and faster'),
  ModelInfo('gemini-flash-latest', 'Gemini Flash', 'Google', false, 'Google\'s current Flash model. Great for Bangla and photos (free tier has limits)'),
  ModelInfo('gemini-3.5-flash-lite', 'Gemini Flash-Lite', 'Google', false, 'Lighter and faster (free tier has limits)'),
  ModelInfo('cognitivecomputations/dolphin-mistral-24b-venice-edition', 'Venice Uncensored', 'OpenRouter', true,
      'Paid: needs OpenRouter credit. Less restricted'),
];
List<ModelInfo> freeModels = [];
ModelInfo modelById(String id) {
  for (final m in modelList) {
    if (m.id == id) return m;
  }
  for (final m in freeModels) {
    if (m.id == id) return m;
  }
  return ModelInfo(id, id.split('/').last.replaceAll(':free', ''), 'OpenRouter Free', false, '');
}

const defaultSystem =
    'You are a helpful, friendly assistant. Reply in the same language the user writes (English, Bangla or Banglish). Keep answers natural and concise unless the user asks for detail.';

const quickActions = <String, String>{
  'Continue': 'Continue from where you stopped.',
  'Explain': 'Explain your last response in simple words.',
  'Summarize': 'Summarize your last response briefly.',
  'Rewrite': 'Rewrite your last response with better wording.',
  'Shorter': 'Make your last response shorter.',
  'Longer': 'Make your last response longer and more detailed.',
  'Translate': 'Translate your last response to Bangla. If it is already Bangla, translate it to English.',
};

class Project {
  String id, name, instructions;
  Project({required this.id, required this.name, this.instructions = ''});
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'instructions': instructions};
  factory Project.fromJson(Map j) => Project(
        id: j['id'] as String,
        name: (j['name'] ?? 'Project') as String,
        instructions: (j['instructions'] ?? '') as String,
      );
}

class AppSettings {
  static ThemeMode theme = ThemeMode.system;
  static String model = modelList.first.id;
  static String mode = 'Bondhu';
  static double temp = 0.8;
  static String custom = '';
  static String instructions = '';
  static List<String> memory = [];
  static List<Project> projects = [];
  static bool memoryOn = true;
  static int profileUpdated = 0;
  static final themeNotifier = ValueNotifier<ThemeMode>(ThemeMode.system);

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    theme = ThemeMode.values[(p.getInt('theme') ?? 0).clamp(0, 2)];
    model = p.getString('dmodel') ?? model;
    mode = p.getString('dmode') ?? mode;
    temp = p.getDouble('temp') ?? temp;
    custom = p.getString('custom') ?? '';
    instructions = p.getString('instr') ?? '';
    memory = p.getStringList('memory') ?? [];
    memoryOn = p.getBool('memoryOn') ?? true;
    try {
      projects = (jsonDecode(p.getString('projects') ?? '[]') as List).map((e) => Project.fromJson(e as Map)).toList();
    } catch (_) {}
    profileUpdated = p.getInt('profUpd') ?? 0;
    themeNotifier.value = theme;
  }

  static Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('theme', theme.index);
    await p.setString('dmodel', model);
    await p.setString('dmode', mode);
    await p.setDouble('temp', temp);
    await p.setString('custom', custom);
    await p.setString('instr', instructions);
    await p.setStringList('memory', memory);
    await p.setBool('memoryOn', memoryOn);
    await p.setString('projects', jsonEncode(projects.map((e) => e.toJson()).toList()));
    await p.setInt('profUpd', profileUpdated);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.load();
  await Supabase.initialize(url: 'https://ydhsxmhbfhuujkeqwuel.supabase.co', anonKey: anonKey);
  runApp(const MyApp());
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  const ink = Color(0xFF1B1F3B);
  final gold = dark ? const Color(0xFFD8B25A) : const Color(0xFFB8892B);
  final bg = dark ? const Color(0xFF0F111A) : const Color(0xFFFAF6EE);
  final surf = dark ? const Color(0xFF161927) : const Color(0xFFFFFDF8);
  final hi = dark ? const Color(0xFF1F2335) : const Color(0xFFF3ECDD);
  final hiest = dark ? const Color(0xFF272C42) : const Color(0xFFE9E0CC);
  final text = dark ? const Color(0xFFEDE8DC) : const Color(0xFF1D1B16);
  final sub = dark ? const Color(0xFF9EA2B5) : const Color(0xFF6B655A);
  final line = dark ? const Color(0xFF2E3350) : const Color(0xFFE4DCCB);
  final cs = ColorScheme.fromSeed(seedColor: ink, brightness: b).copyWith(
    primary: dark ? gold : ink,
    onPrimary: dark ? const Color(0xFF14110A) : const Color(0xFFFAF6EE),
    primaryContainer: dark ? const Color(0xFF2A2F4A) : const Color(0xFFEFE6D2),
    onPrimaryContainer: text,
    secondary: gold,
    surface: surf,
    surfaceContainerHigh: hi,
    surfaceContainerHighest: hiest,
    onSurface: text,
    onSurfaceVariant: sub,
    outline: line,
    outlineVariant: line,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'serif', fontSize: 19, fontWeight: FontWeight.w600, color: text),
    ),
    drawerTheme: DrawerThemeData(backgroundColor: surf),
    dividerTheme: DividerThemeData(color: line, space: 1, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: dark ? hiest : ink,
      contentTextStyle: TextStyle(color: dark ? text : const Color(0xFFFAF6EE)),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surf,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: line)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surf,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: hi,
      side: BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: TextStyle(color: text, fontSize: 13),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: AppSettings.themeNotifier,
        builder: (_, mode, __) => MaterialApp(
          title: appName,
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          home: const ChatPage(),
        ),
      );
}

// ---------------- Auto update (GitHub Releases, no API rate limits) ----------------
class Updater {
  static void _toast(BuildContext c, String t) {
    if (!c.mounted) return;
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));
  }

  static Future<void> check(BuildContext context, {bool manual = false}) async {
    final client = http.Client();
    try {
      final info = await PackageInfo.fromPlatform();
      final cur = int.tryParse(info.buildNumber) ?? 0;
      // github.com/<repo>/releases/latest redirects to .../releases/tag/build-N (no API, no rate limit)
      final req = http.Request('GET', Uri.parse('https://github.com/$updateRepo/releases/latest'))
        ..followRedirects = false;
      final res = await client.send(req).timeout(const Duration(seconds: 15));
      await res.stream.drain();
      final loc = res.headers['location'] ?? '';
      final m = RegExp(r'/tag/build-(\d+)').firstMatch(loc);
      if (m == null) {
        if (manual) _toast(context, 'Could not find a release yet (HTTP ${res.statusCode}).');
        return;
      }
      final latest = int.parse(m.group(1)!);
      if (latest <= cur) {
        if (manual) _toast(context, "You're up to date (build $cur)");
        return;
      }
      if (!context.mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Update available'),
          content: Text('A new version is ready.\nBuild $cur → $latest'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Later')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Update')),
          ],
        ),
      );
      if (go == true && context.mounted) {
        await _download(context, 'https://github.com/$updateRepo/releases/download/build-$latest/my-chat.apk');
      }
    } catch (e) {
      if (manual) _toast(context, 'Update check failed: $e');
    } finally {
      client.close();
    }
  }

  static Future<void> _download(BuildContext context, String apkUrl) async {
    final progress = ValueNotifier<double?>(null);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Downloading...'),
        content: ValueListenableBuilder<double?>(
          valueListenable: progress,
          builder: (_, v, __) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: v),
              const SizedBox(height: 8),
              Text(v == null ? '' : '${(v * 100).toInt()}%'),
            ],
          ),
        ),
      ),
    );
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/update.apk');
      final client = http.Client();
      final res = await client.send(http.Request('GET', Uri.parse(apkUrl)));
      if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
      final total = res.contentLength ?? 0;
      var got = 0;
      final sink = file.openWrite();
      await for (final chunk in res.stream) {
        got += chunk.length;
        sink.add(chunk);
        if (total > 0) progress.value = got / total;
      }
      await sink.close();
      client.close();
      if (context.mounted) Navigator.pop(context);
      final result = await OpenFilex.open(file.path, type: 'application/vnd.android.package-archive');
      if (result.type != ResultType.done && context.mounted) {
        _toast(context, 'Allow installing apps for ${appName}, then tap Update again. (${result.message})');
      }
    } catch (e) {
      if (context.mounted) Navigator.pop(context);
      _toast(context, 'Download error: $e');
    }
  }
}

// ---------------- Library storage (images + files) ----------------
class Lib {
  static Future<List<Map<String, dynamic>>> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      return (jsonDecode(p.getString('library') ?? '[]') as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _write(List<Map<String, dynamic>> l) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('library', jsonEncode(l));
  }

  static Future<Map<String, String>> addBytes(Uint8List bytes,
      {required String kind, required String source, required String name}) async {
    final dir = await getApplicationDocumentsDirectory();
    final d = Directory('${dir.path}/library');
    if (!await d.exists()) await d.create(recursive: true);
    final ts = DateTime.now().millisecondsSinceEpoch;
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final f = File('${d.path}/${ts}_$safe');
    await f.writeAsBytes(bytes);
    final list = await load();
    list.insert(0, {'kind': kind, 'source': source, 'path': f.path, 'name': name, 'ts': ts});
    await _write(list);
    return {'kind': kind, 'path': f.path, 'name': name};
  }

  static Future<void> remove(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    final list = await load();
    list.removeWhere((e) => e['path'] == path);
    await _write(list);
  }
}

// ---------------- File reading / creating ----------------
final Map<String, String> _textCache = {};

Future<String> extractText(String path) async {
  if (_textCache.containsKey(path)) return _textCache[path]!;
  String out;
  try {
    final lower = path.toLowerCase();
    final bytes = await File(path).readAsBytes();
    if (lower.endsWith('.pdf')) {
      final doc = sf.PdfDocument(inputBytes: bytes);
      out = sf.PdfTextExtractor(doc).extractText();
      doc.dispose();
      if (out.trim().isEmpty) {
        out = '[No text found in this PDF. It may be scanned. Send its pages as photos instead.]';
      }
    } else if (lower.endsWith('.docx')) {
      final z = ZipDecoder().decodeBytes(bytes);
      var xml = '';
      for (final f in z.files) {
        if (f.name == 'word/document.xml') xml = utf8.decode(f.content as List<int>, allowMalformed: true);
      }
      out = xml
          .replaceAll('</w:p>', '\n')
          .replaceAll('<w:tab/>', '\t')
          .replaceAll(RegExp(r'<[^>]+>'), '')
          .replaceAll('&amp;', '&')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&apos;', "'");
    } else {
      out = utf8.decode(bytes, allowMalformed: true);
    }
  } catch (e) {
    out = '[Could not read file: $e]';
  }
  if (out.length > 20000) out = '${out.substring(0, 20000)}\n[...truncated]';
  _textCache[path] = out;
  return out;
}

String _x(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

String _runs(String line, {bool bold = false, int? size, bool mono = false}) {
  final parts = line.split('**');
  final b = StringBuffer();
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isEmpty) continue;
    final isB = bold || i.isOdd;
    b.write('<w:r><w:rPr>'
        '${mono ? '<w:rFonts w:ascii="Courier New" w:hAnsi="Courier New"/>' : ''}'
        '${isB ? '<w:b/>' : ''}'
        '${size != null ? '<w:sz w:val="$size"/>' : ''}'
        '</w:rPr><w:t xml:space="preserve">${_x(parts[i])}</w:t></w:r>');
  }
  return b.toString();
}

Uint8List buildDocx(String text) {
  final body = StringBuffer();
  var code = false;
  for (final raw in text.split('\n')) {
    final line = raw.trimRight();
    if (line.trimLeft().startsWith('```')) {
      code = !code;
      continue;
    }
    if (code) {
      body.write('<w:p>${_runs(line, mono: true)}</w:p>');
      continue;
    }
    final h = RegExp(r'^(#{1,3})\s+(.*)$').firstMatch(line);
    if (h != null) {
      final sz = [0, 36, 30, 26][h.group(1)!.length];
      body.write('<w:p>${_runs(h.group(2)!, bold: true, size: sz)}</w:p>');
      continue;
    }
    final bl = RegExp(r'^\s*[-*]\s+(.*)$').firstMatch(line);
    body.write('<w:p>${_runs(bl != null ? '• ${bl.group(1)}' : line)}</w:p>');
  }
  const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  final doc = '$head<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>$body'
      '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" w:header="708" w:footer="708" w:gutter="0"/></w:sectPr></w:body></w:document>';
  const ct = '$head<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>';
  const rels = '$head<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>';
  final a = Archive();
  void add(String n, String c) {
    final b = utf8.encode(c);
    a.addFile(ArchiveFile(n, b.length, b));
  }

  add('[Content_Types].xml', ct);
  add('_rels/.rels', rels);
  add('word/document.xml', doc);
  final out = ZipEncoder().encode(a);
  return Uint8List.fromList(out as List<int>);
}

Future<Map<String, String>> createExport(String fmt, String text, String title) async {
  final base = title.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
  final stem = base.isEmpty ? 'reply' : (base.length > 24 ? base.substring(0, 24) : base);
  late Uint8List bytes;
  if (fmt == 'txt') {
    bytes = Uint8List.fromList(utf8.encode(text));
  } else if (fmt == 'docx') {
    bytes = buildDocx(text);
  } else {
    final html = '<!doctype html><html><head><meta charset="utf-8"><style>'
        'body{font-family:sans-serif;font-size:12pt;line-height:1.5}'
        'pre{background:#f3f3f3;padding:8px;white-space:pre-wrap}code{font-family:monospace}'
        'table{border-collapse:collapse}td,th{border:1px solid #999;padding:4px}'
        '</style></head><body>${md.markdownToHtml(text, extensionSet: md.ExtensionSet.gitHubFlavored)}</body></html>';
    bytes = await Printing.convertHtml(html: html, format: PdfPageFormat.a4);
  }
  return Lib.addBytes(bytes, kind: 'file', source: 'created', name: '$stem.$fmt');
}

// ---------------- Pages ----------------
void viewImage(BuildContext context, String path) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: File(path).existsSync()
              ? InteractiveViewer(child: Image.file(File(path)))
              : const Text('This image is not available on this device'),
        ),
      ),
    ),
  );
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  List<Map<String, dynamic>> items = [];
  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final l = await Lib.load();
    if (mounted) setState(() => items = l);
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete from Library?'),
        content: Text(e['name'].toString()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await Lib.remove(e['path'] as String);
      await _reload();
    }
  }

  String _date(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.day}/${d.month}/${d.year}';
  }

  Widget _empty(String t) => Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey))));

  @override
  Widget build(BuildContext context) {
    final images = items.where((e) => e['kind'] == 'image').toList();
    final files = items.where((e) => e['kind'] == 'file').toList();
    Widget fileSection(String title, String source) {
      final l = files.where((e) => e['source'] == source).toList();
      if (l.isEmpty) return const SizedBox.shrink();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600)),
        ),
        ...l.map((e) => ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(e['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(_date(e['ts'] as int)),
              onTap: () => OpenFilex.open(e['path'] as String),
              trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(e)),
            )),
      ]);
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Library'),
          bottom: const TabBar(tabs: [Tab(text: 'Images'), Tab(text: 'Files')]),
        ),
        body: TabBarView(children: [
          images.isEmpty
              ? _empty('No images yet.\nPhotos you add to chats appear here.')
              : GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
                  itemCount: images.length,
                  itemBuilder: (_, i) {
                    final e = images[i];
                    return GestureDetector(
                      onTap: () => viewImage(context, e['path'] as String),
                      onLongPress: () => _delete(e),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(File(e['path'] as String), fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(color: Colors.black12, child: const Icon(Icons.broken_image))),
                      ),
                    );
                  },
                ),
          files.isEmpty
              ? _empty('No files yet.\nFiles you attach or create (PDF, DOCX, TXT) appear here.')
              : ListView(children: [fileSection('Uploaded', 'uploaded'), fileSection('Created', 'created')]),
        ]),
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  final List<Chat> chats;
  final void Function(Chat) onOpen;
  const SearchPage({super.key, required this.chats, required this.onOpen});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final ql = q.toLowerCase();
    final list = widget.chats
        .where((c) => ql.isEmpty || c.title.toLowerCase().contains(ql) || c.msgs.any((m) => m.content.toLowerCase().contains(ql)))
        .toList()
      ..sort((a, b) => b.updated.compareTo(a.updated));
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          onChanged: (v) => setState(() => q = v),
          decoration: const InputDecoration(hintText: 'Search chats', border: InputBorder.none),
        ),
      ),
      body: list.isEmpty
          ? const Center(child: Text('No results', style: TextStyle(color: Colors.grey)))
          : ListView(
              children: list.map((c) {
                String snippet = '';
                if (ql.isNotEmpty) {
                  for (final m in c.msgs) {
                    final i = m.content.toLowerCase().indexOf(ql);
                    if (i >= 0) {
                      final s = i > 20 ? i - 20 : 0;
                      snippet = m.content.substring(s, (s + 70) > m.content.length ? m.content.length : s + 70).replaceAll('\n', ' ');
                      break;
                    }
                  }
                }
                return ListTile(
                  title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: snippet.isEmpty ? null : Text(snippet, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () {
                    widget.onOpen(c);
                    Navigator.pop(context);
                  },
                );
              }).toList(),
            ),
    );
  }
}

class _GridPainter extends CustomPainter {
  final Color color;
  _GridPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final horizon = size.height * 0.40;
    final cx = size.width / 2;
    final depth = size.height * 0.20;
    for (var i = -14; i <= 14; i++) {
      final paint = Paint()
        ..color = color.withAlpha((38 - i.abs() * 2).clamp(6, 38))
        ..strokeWidth = 1;
      canvas.drawLine(Offset(cx, horizon), Offset(cx + i * size.width / 7, horizon + depth), paint);
    }
    for (var k = 0; k <= 12; k++) {
      final t = k / 12;
      final y = horizon + depth * t * t;
      final paint = Paint()
        ..color = color.withAlpha((40 * (1 - t * 0.7)).toInt())
        ..strokeWidth = 1;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => old.color != color;
}

class LoginPage extends StatelessWidget {
  final VoidCallback onGoogle;
  const LoginPage({super.key, required this.onGoogle});

  Widget _pill(BuildContext context, Widget icon, String label, VoidCallback f, {bool subtle = false}) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: subtle ? Colors.transparent : cs.primary,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: f,
        child: SizedBox(
          height: 58,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            icon,
            const SizedBox(width: 12),
            Text(label, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: subtle ? cs.onSurfaceVariant : cs.onPrimary)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _GridPainter(cs.secondary))),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(children: [
                  const Spacer(flex: 3),
                  const Text(appName, style: TextStyle(fontFamily: 'serif', fontSize: 64, fontWeight: FontWeight.w600, letterSpacing: 2)),
                  const SizedBox(height: 14),
                  Container(width: 56, height: 2, color: cs.secondary),
                  const Spacer(flex: 4),
                  const Text('Welcome to $appName.', style: TextStyle(fontFamily: 'serif', fontSize: 23)),
                  const SizedBox(height: 12),
                  Text('Your free AI chat in Bangla and English.\nSign in to continue.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant)),
                  const Spacer(flex: 2),
                  _pill(
                    context,
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: const Text('G', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF4285F4))),
                    ),
                    'Continue with Google',
                    onGoogle,
                  ),
                  const Spacer(flex: 2),
                  Text('Your chats are stored securely in your account.',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  const SizedBox(height: 24),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class Msg {
  String role;
  String content;
  int ts;
  bool error;
  int rating;
  String via;
  List<Map<String, String>> atts;
  Msg(this.role, this.content,
      {int? ts, this.error = false, this.rating = 0, this.via = '', List<Map<String, String>>? atts})
      : ts = ts ?? DateTime.now().millisecondsSinceEpoch,
        atts = atts ?? [];
  Map<String, dynamic> toJson() =>
      {'role': role, 'content': content, 'ts': ts, 'error': error, 'rating': rating, 'via': via, 'atts': atts};
  factory Msg.fromJson(Map j) => Msg(j['role'] as String, j['content'] as String,
      ts: j['ts'] as int?,
      error: (j['error'] ?? false) as bool,
      rating: (j['rating'] ?? 0) as int,
      via: (j['via'] ?? '') as String,
      atts: ((j['atts'] ?? []) as List).map((e) => Map<String, String>.from(e as Map)).toList());
}

class Chat {
  String id, title, model, persona;
  List<Msg> msgs;
  int updated;
  bool pinned, archived;
  String? projectId;
  Chat({
    required this.id,
    this.title = 'New chat',
    required this.model,
    this.persona = 'Bondhu',
    List<Msg>? msgs,
    int? updated,
    this.pinned = false,
    this.archived = false,
    this.projectId,
  })  : msgs = msgs ?? [],
        updated = updated ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'model': model,
        'persona': persona,
        'updated': updated,
        'pinned': pinned,
        'archived': archived,
        'projectId': projectId,
        'msgs': msgs.map((m) => m.toJson()).toList(),
      };

  factory Chat.fromJson(Map j) => Chat(
        id: j['id'] as String,
        title: (j['title'] ?? 'New chat') as String,
        model: (j['model'] ?? modelList.first.id) as String,
        persona: (j['persona'] ?? 'Bondhu') as String,
        updated: j['updated'] as int?,
        pinned: (j['pinned'] ?? false) as bool,
        archived: (j['archived'] ?? false) as bool,
        projectId: j['projectId'] as String?,
        msgs: ((j['msgs'] ?? []) as List).map((e) => Msg.fromJson(e as Map)).toList(),
      );
}

class CodeBlockBuilder extends MarkdownElementBuilder {
  final void Function(String) onCopy;
  CodeBlockBuilder(this.onCopy);
  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    final code = element.textContent.trimRight();
    var lang = '';
    final kids = element.children;
    if (kids != null && kids.isNotEmpty && kids.first is md.Element) {
      lang = ((kids.first as md.Element).attributes['class'] ?? '').replaceFirst('language-', '');
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
          child: Row(children: [
            Text(lang.isEmpty ? 'code' : lang, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            const Spacer(),
            TextButton.icon(
              onPressed: () => onCopy(code),
              icon: const Icon(Icons.copy, size: 14),
              label: const Text('Copy'),
              style: TextButton.styleFrom(foregroundColor: Colors.white70, visualDensity: VisualDensity.compact),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(code,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: Colors.white)),
          ),
        ),
      ]),
    );
  }
}

class _Dots extends StatefulWidget {
  const _Dots();
  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, __) => Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final t = ((c.value * 3) - i).clamp(0.0, 1.0).toDouble();
            final o = 0.3 + 0.7 * (t < 0.5 ? t * 2 : (1 - t) * 2);
            return Padding(
              padding: const EdgeInsets.all(3),
              child: Opacity(opacity: o, child: CircleAvatar(radius: 4, backgroundColor: Theme.of(context).colorScheme.secondary)),
            );
          }),
        ),
      );
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ctrl = TextEditingController();
  final sc = ScrollController();
  final focus = FocusNode();
  List<Chat> chats = [];
  Chat? current;
  String query = '';
  bool showArchived = false;
  bool busy = false;
  bool ready = false;
  bool _stop = false;
  bool _stick = true;
  bool _showJump = false;
  http.Client? _client;
  StreamSubscription? _authSub;
  Timer? _syncTimer;
  bool _syncing = false;
  String _lastSync = '';

  @override
  void initState() {
    super.initState();
    focus.addListener(() => setState(() {}));
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((d) {
      if (mounted) setState(() {});
      if (d.session != null && d.event == AuthChangeEvent.signedIn) {
        _loadFreeModels();
        Future.delayed(const Duration(seconds: 1), () => syncNow(manual: true));
      }
    });
    sc.addListener(() {
      if (!sc.hasClients) return;
      _stick = sc.position.maxScrollExtent - sc.position.pixels < 120;
      final show = !_stick && sc.position.maxScrollExtent > 400;
      if (show != _showJump) setState(() => _showJump = show);
    });
    _load();
    _loadFreeModels();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) Updater.check(context);
      });
    });
  }

  // ---------- projects ----------
  Future<String?> _prompt(String title, String initial, {String hint = '', int lines = 1}) async {
    final t = TextEditingController(text: initial);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: t,
          autofocus: true,
          minLines: 1,
          maxLines: lines,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    return ok == true ? t.text.trim() : null;
  }

  Future<void> _projectsChanged() async {
    AppSettings.profileUpdated = DateTime.now().millisecondsSinceEpoch;
    await AppSettings.save();
    _scheduleSync();
  }

  Future<void> _newProject() async {
    final name = await _prompt('New project', '', hint: 'Project name');
    if (name == null || name.isEmpty) return;
    setState(() => AppSettings.projects.add(Project(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name)));
    await _projectsChanged();
  }

  void _moveToProject(Chat x) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(
            leading: const Icon(Icons.chat_bubble_outline),
            title: const Text('No project'),
            selected: x.projectId == null,
            onTap: () {
              setState(() {
                x.projectId = null;
                x.updated = DateTime.now().millisecondsSinceEpoch;
              });
              _save();
              Navigator.pop(ctx);
            },
          ),
          if (AppSettings.projects.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Create a project first (+ next to Projects).', style: TextStyle(color: Colors.grey)),
            ),
          for (final p in AppSettings.projects)
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(p.name),
              selected: x.projectId == p.id,
              onTap: () {
                setState(() {
                  x.projectId = p.id;
                  x.updated = DateTime.now().millisecondsSinceEpoch;
                });
                _save();
                Navigator.pop(ctx);
              },
            ),
        ]),
      ),
    );
  }

  void _openProject(Project p) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StatefulBuilder(builder: (ctx, setS) {
          final list = chats.where((x) => x.projectId == p.id && !x.archived).toList()
            ..sort((a, b) => b.updated.compareTo(a.updated));
          return Scaffold(
            appBar: AppBar(
              title: Text(p.name),
              actions: [
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'rename') {
                      final n = await _prompt('Rename project', p.name);
                      if (n != null && n.isNotEmpty) {
                        p.name = n;
                        await _projectsChanged();
                        setState(() {});
                        setS(() {});
                      }
                    }
                    if (v == 'delete') {
                      if (await _confirm('Delete project?', 'Chats are kept, but removed from this project.')) {
                        for (final x in chats.where((x) => x.projectId == p.id)) {
                          x.projectId = null;
                        }
                        setState(() => AppSettings.projects.remove(p));
                        await _projectsChanged();
                        await _save();
                        if (ctx.mounted) Navigator.pop(ctx);
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(value: 'delete', child: Text('Delete project')),
                  ],
                ),
              ],
            ),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.tune),
                  title: const Text('Project instructions'),
                  subtitle: Text(
                    p.instructions.isEmpty ? 'Tap to add instructions used in every chat of this project' : p.instructions,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () async {
                    final t = await _prompt('Project instructions', p.instructions,
                        hint: 'e.g. Always answer as a Flutter expert', lines: 6);
                    if (t != null) {
                      p.instructions = t;
                      await _projectsChanged();
                      setS(() {});
                    }
                  },
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  final n = _newChat()..projectId = p.id;
                  setState(() {
                    chats.insert(0, n);
                    current = n;
                  });
                  _save();
                  Navigator.popUntil(ctx, (r) => r.isFirst);
                },
                icon: const Icon(Icons.add),
                label: const Text('New chat in project'),
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No chats in this project yet', style: TextStyle(color: Colors.grey))),
                ),
              ...list.map((x) => ListTile(
                    leading: const Icon(Icons.chat_bubble_outline, size: 20),
                    title: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(_group(x.updated)),
                    onTap: () {
                      setState(() {
                        current = x;
                        _stick = true;
                      });
                      Navigator.popUntil(ctx, (r) => r.isFirst);
                      _scrollDown(force: true);
                    },
                  )),
            ]),
          );
        }),
      ),
    );
  }

  // ---------- pages ----------
  void _openSearch() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SearchPage(
          chats: chats.where((x) => !x.archived).toList(),
          onOpen: (x) {
            setState(() {
              current = x;
              _stick = true;
            });
            _scrollDown(force: true);
          },
        ),
      ),
    );
  }

  void _openArchived() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StatefulBuilder(builder: (ctx, setS) {
          final list = chats.where((x) => x.archived).toList()..sort((a, b) => b.updated.compareTo(a.updated));
          return Scaffold(
            appBar: AppBar(title: const Text('Archived chats')),
            body: list.isEmpty
                ? const Center(child: Text('No archived chats', style: TextStyle(color: Colors.grey)))
                : ListView(
                    children: list
                        .map((x) => ListTile(
                              title: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(modelById(x.model).name),
                              onTap: () {
                                setState(() => current = x);
                                Navigator.popUntil(ctx, (r) => r.isFirst);
                                _scrollDown(force: true);
                              },
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(
                                  icon: const Icon(Icons.unarchive_outlined),
                                  tooltip: 'Unarchive',
                                  onPressed: () {
                                    _archive(x);
                                    setS(() {});
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: 'Delete',
                                  onPressed: () async {
                                    await _delete(x);
                                    setS(() {});
                                  },
                                ),
                              ]),
                            ))
                        .toList(),
                  ),
          );
        }),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          onClearAll: _clearAll,
          onExportAll: () => _copy(chats.map(_exportText).join('\n-----\n'), 'All chats copied'),
          onSignIn: _signIn,
          onSignOut: _signOut,
          onSync: () => syncNow(manual: true),
          onProfileChanged: _scheduleSync,
          onCheckUpdate: () => Updater.check(context, manual: true),
          onOpenArchived: _openArchived,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _drawer(Chat c) {
    final cs = Theme.of(context).colorScheme;
    return Drawer(
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(children: [
              Icon(Icons.auto_awesome, color: cs.primary),
              const SizedBox(width: 10),
              const Text(appName, style: TextStyle(fontFamily: 'serif', fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
            ]),
          ),
          Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 20), color: cs.secondary.withAlpha(110)),
          const SizedBox(height: 6),
          ListTile(
            dense: true,
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Library'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const LibraryPage()));
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
            child: Row(children: [
              const Text('PROJECTS', style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: Colors.grey, fontWeight: FontWeight.w600)),
              const Spacer(),
              IconButton(icon: const Icon(Icons.add, size: 20), tooltip: 'New project', onPressed: _newProject),
            ]),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 190),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: AppSettings.projects.isEmpty
                  ? [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Text('No projects yet', style: TextStyle(color: Colors.grey, fontSize: 13)),
                      )
                    ]
                  : AppSettings.projects
                      .map((p) => ListTile(
                            dense: true,
                            leading: const Icon(Icons.folder_outlined, size: 20),
                            title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onTap: () {
                              Navigator.pop(context);
                              _openProject(p);
                            },
                          ))
                      .toList(),
            ),
          ),
          const Divider(height: 1, thickness: 1),
          Expanded(child: ListView(children: _chatTiles())),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Row(children: [
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Settings',
                onPressed: () {
                  Navigator.pop(context);
                  _openSettings();
                },
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    Navigator.pop(context);
                    _openSearch();
                  },
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(20)),
                    child: Row(children: [
                      Icon(Icons.search, size: 18, color: cs.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Text('Search', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14)),
                    ]),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_square),
                tooltip: 'New chat',
                onPressed: () {
                  Navigator.pop(context);
                  _newChatTap();
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  // ---------- attachments ----------
  final List<Map<String, String>> pending = [];

  void _attachMenu() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_outlined),
            title: const Text('Photo library'),
            onTap: () {
              Navigator.pop(ctx);
              _pickImage(ImageSource.gallery);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Camera'),
            onTap: () {
              Navigator.pop(ctx);
              _pickImage(ImageSource.camera);
            },
          ),
          ListTile(
            leading: const Icon(Icons.attach_file),
            title: const Text('File (PDF, DOCX, TXT...)'),
            onTap: () {
              Navigator.pop(ctx);
              _pickFile();
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _pickImage(ImageSource src) async {
    if (pending.where((a) => a['kind'] == 'image').length >= 4) {
      _toast('Up to 4 images per message');
      return;
    }
    try {
      final x = await ImagePicker().pickImage(source: src, maxWidth: 1280, maxHeight: 1280, imageQuality: 80);
      if (x == null) return;
      final a = await Lib.addBytes(await x.readAsBytes(),
          kind: 'image', source: 'uploaded', name: 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg');
      if (mounted) setState(() => pending.add(a));
    } catch (e) {
      _toast('Could not add image: $e');
    }
  }

  Future<void> _pickFile() async {
    if (pending.any((a) => a['kind'] == 'file')) {
      _toast('One file per message');
      return;
    }
    try {
      final r = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'txt', 'md', 'csv', 'json', 'xml', 'html', 'css', 'js', 'py', 'dart', 'java', 'kt', 'c', 'cpp', 'yaml', 'yml', 'log'],
      );
      final path = r?.files.single.path;
      if (path == null) return;
      final a = await Lib.addBytes(await File(path).readAsBytes(),
          kind: 'file', source: 'uploaded', name: path.split('/').last);
      if (mounted) setState(() => pending.add(a));
    } catch (e) {
      _toast('Could not add file: $e');
    }
  }

  Future<dynamic> _apiContent(Msg m, bool withImages) async {
    if (m.atts.isEmpty) return m.content;
    var text = m.content;
    for (final a in m.atts) {
      if (a['kind'] == 'file') {
        final t = await extractText(a['path']!);
        text = '[Attached file: ${a['name']}]\n$t\n\n$text';
      }
    }
    final imgs = m.atts.where((a) => a['kind'] == 'image').toList();
    if (imgs.isEmpty) return text;
    if (!withImages) return '$text\n[${imgs.length} image(s) were attached earlier]';
    final parts = <Map<String, dynamic>>[
      {'type': 'text', 'text': text.trim().isEmpty ? 'Describe this image.' : text}
    ];
    for (final a in imgs) {
      final f = File(a['path']!);
      if (await f.exists()) {
        parts.add({
          'type': 'image_url',
          'image_url': {'url': 'data:image/jpeg;base64,${base64Encode(await f.readAsBytes())}'}
        });
      }
    }
    return parts;
  }

  Widget _attWrap(Msg m) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.end,
          children: m.atts.map<Widget>((a) {
            if (a['kind'] == 'image') {
              final f = File(a['path']!);
              return GestureDetector(
                onTap: () => viewImage(context, a['path']!),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: f.existsSync()
                      ? Image.file(f, width: 140, height: 140, fit: BoxFit.cover)
                      : Container(width: 140, height: 140, color: Colors.black12, child: const Icon(Icons.broken_image)),
                ),
              );
            }
            return Chip(avatar: const Icon(Icons.description, size: 16), label: Text(a['name'] ?? 'file'));
          }).toList(),
        ),
      );

  Future<void> _export(Msg m, String f) async {
    _toast('Creating ${f.toUpperCase()}...');
    try {
      final a = await createExport(f, m.content, current?.title ?? 'reply');
      _toast('Saved to Library');
      await OpenFilex.open(a['path']!);
    } catch (e) {
      _toast('Export failed: $e');
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _syncTimer?.cancel();
    super.dispose();
  }

  SupabaseClient get _sb => Supabase.instance.client;
  User? get _user => _sb.auth.currentUser;

  Future<void> _signIn() async {
    try {
      await _sb.auth.signInWithOAuth(OAuthProvider.google, redirectTo: 'io.mychat.app://login-callback/');
    } catch (e) {
      _toast('Login error: $e');
    }
  }

  Future<void> _signOut() async {
    await _sb.auth.signOut();
    if (mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      setState(() {});
    }
    _toast('Signed out');
  }

  void _scheduleSync() {
    if (_user == null) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(seconds: 3), () => syncNow());
  }

  Future<void> _tomb(List<String> ids) async {
    final p = await SharedPreferences.getInstance();
    final t = (p.getStringList('tombstones') ?? []).toSet()..addAll(ids);
    await p.setStringList('tombstones', t.toList());
  }

  Future<void> syncNow({bool manual = false}) async {
    final u = _user;
    if (u == null || _syncing || !ready) return;
    if (busy) {
      _scheduleSync();
      return;
    }
    setState(() => _syncing = true);
    try {
      final p = await SharedPreferences.getInstance();
      final tomb = (p.getStringList('tombstones') ?? []).toSet();
      final rows = await _sb.from('chats').select('id,updated_at,deleted,data').eq('user_id', u.id);
      final remote = <String, Map<String, dynamic>>{};
      for (final r in rows) {
        remote[r['id'] as String] = r;
      }
      final curId = current?.id;

      // pull
      for (final r in remote.values) {
        final id = r['id'] as String;
        final ru = (r['updated_at'] as num).toInt();
        final idx = chats.indexWhere((c) => c.id == id);
        if (r['deleted'] == true) {
          if (idx >= 0) chats.removeAt(idx);
        } else if (idx < 0) {
          if (!tomb.contains(id)) chats.add(Chat.fromJson(r['data'] as Map));
        } else if (ru > chats[idx].updated) {
          chats[idx] = Chat.fromJson(r['data'] as Map);
        }
      }

      // push
      final now = DateTime.now().millisecondsSinceEpoch;
      final up = <Map<String, dynamic>>[];
      for (final c in chats) {
        if (c.msgs.isEmpty) continue;
        final r = remote[c.id];
        final ru = r == null ? null : (r['updated_at'] as num).toInt();
        if (r == null || r['deleted'] == true || c.updated > (ru ?? 0)) {
          up.add({'user_id': u.id, 'id': c.id, 'updated_at': c.updated, 'deleted': false, 'data': c.toJson()});
        }
      }
      for (final id in tomb) {
        final r = remote[id];
        if (r == null || r['deleted'] != true) {
          up.add({'user_id': u.id, 'id': id, 'updated_at': now, 'deleted': true, 'data': <String, dynamic>{}});
        }
      }
      for (var i = 0; i < up.length; i += 20) {
        await _sb.from('chats').upsert(up.sublist(i, i + 20 > up.length ? up.length : i + 20), onConflict: 'user_id,id');
      }
      await p.remove('tombstones');

      // profile (instructions + memory)
      final pr = await _sb.from('profiles').select().eq('user_id', u.id).maybeSingle();
      final rpu = pr == null ? 0 : (pr['updated_at'] as num).toInt();
      if (pr != null && rpu > AppSettings.profileUpdated) {
        AppSettings.instructions = (pr['instructions'] ?? '') as String;
        AppSettings.memory = ((pr['memory'] ?? []) as List).map((e) => e.toString()).toList();
        AppSettings.projects = ((pr['projects'] ?? []) as List).map((e) => Project.fromJson(e as Map)).toList();
        AppSettings.profileUpdated = rpu;
        await AppSettings.save();
      } else if (AppSettings.profileUpdated > rpu) {
        await _sb.from('profiles').upsert({
          'user_id': u.id,
          'updated_at': AppSettings.profileUpdated,
          'instructions': AppSettings.instructions,
          'memory': AppSettings.memory,
          'projects': AppSettings.projects.map((e) => e.toJson()).toList(),
        }, onConflict: 'user_id');
      }

      if (chats.where((c) => !c.archived).isEmpty) chats.insert(0, _newChat());
      chats.sort((a, b) => b.updated.compareTo(a.updated));
      current = chats.firstWhere((c) => c.id == curId, orElse: () => chats.firstWhere((c) => !c.archived));
      await p.setString('chats', jsonEncode(chats.map((c) => c.toJson()).toList()));
      final t = DateTime.now();
      _lastSync = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
      if (manual) _toast('Sync complete');
    } catch (e) {
      _lastSync = 'failed';
      if (manual) _toast('Sync error: $e');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _loadFreeModels() async {
    final p = await SharedPreferences.getInstance();
    void apply(List l) {
      freeModels = l
          .map((e) => ModelInfo(e['id'] as String, (e['name'] ?? e['id']).toString(), 'OpenRouter Free', false,
              (e['desc'] ?? '').toString()))
          .toList();
    }

    try {
      final cached = p.getString('freeModels');
      if (cached != null) apply(jsonDecode(cached) as List);
    } catch (_) {}
    if (mounted) setState(() {});
    try {
      final r = await http
          .post(Uri.parse(url),
              headers: apiHeaders(),
              body: jsonEncode({'action': 'models'}))
          .timeout(const Duration(seconds: 20));
      final l = jsonDecode(utf8.decode(r.bodyBytes))['models'];
      if (l is List && l.isNotEmpty) {
        apply(l);
        await p.setString('freeModels', jsonEncode(l));
        if (mounted) setState(() {});
      }
    } catch (_) {}
  }

  Chat _newChat() => Chat(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        model: AppSettings.model,
        persona: AppSettings.mode,
      );

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('chats');
    if (raw != null) {
      try {
        chats = (jsonDecode(raw) as List).map((e) => Chat.fromJson(e as Map)).toList();
      } catch (_) {}
    }
    if (chats.isEmpty) chats.add(_newChat());
    chats.sort((a, b) => b.updated.compareTo(a.updated));
    current = chats.firstWhere((c) => !c.archived, orElse: () {
      final c = _newChat();
      chats.insert(0, c);
      return c;
    });
    if (mounted) setState(() => ready = true);
    _scrollDown(force: true);
    if (_user != null) syncNow();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('chats', jsonEncode(chats.map((c) => c.toJson()).toList()));
    _scheduleSync();
  }

  String _systemFor(Chat c) {
    var s = defaultSystem;
    if (c.projectId != null) {
      final pr = AppSettings.projects.where((x) => x.id == c.projectId);
      if (pr.isNotEmpty && pr.first.instructions.trim().isNotEmpty) {
        s += '\n\nProject instructions (${pr.first.name}):\n${pr.first.instructions.trim()}';
      }
    }
    if (AppSettings.instructions.trim().isNotEmpty) {
      s += '\n\nUser custom instructions:\n${AppSettings.instructions.trim()}';
    }
    if (AppSettings.memoryOn && AppSettings.memory.isNotEmpty) {
      s += '\n\nThings to remember about the user:\n${AppSettings.memory.map((m) => '- $m').join('\n')}';
    }
    return s;
  }

  void _scrollDown({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (sc.hasClients && (force || _stick)) sc.jumpTo(sc.position.maxScrollExtent);
    });
  }

  void _toast(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)));
  }

  void _copy(String t, [String msg = 'Copied']) {
    Clipboard.setData(ClipboardData(text: t));
    _toast(msg);
  }

  Future<bool> _confirm(String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
        ],
      ),
    );
    return ok == true;
  }

  // ---------- sending / streaming ----------
  Future<void> send([String? override]) async {
    final text = (override ?? ctrl.text).trim();
    final hasAtt = override == null && pending.isNotEmpty;
    if ((text.isEmpty && !hasAtt) || busy || current == null) return;
    final chat = current!;
    HapticFeedback.selectionClick();
    final mm = RegExp(r'^(remember|mone rakho|mone rekho|মনে রাখো|মনে রেখো)\s*[:,\-]?\s*(.+)$',
            caseSensitive: false, dotAll: true)
        .firstMatch(text);
    if (mm != null && AppSettings.memoryOn) {
      var item = mm.group(2)!.trim();
      if (item.length > 300) item = item.substring(0, 300);
      if (AppSettings.memory.length < 50 && !AppSettings.memory.contains(item)) {
        AppSettings.memory.add(item);
        AppSettings.profileUpdated = DateTime.now().millisecondsSinceEpoch;
        await AppSettings.save();
        _scheduleSync();
        _toast('Saved to memory');
      }
    }
    if (override == null) ctrl.clear();
    setState(() {
      final atts = hasAtt ? List<Map<String, String>>.from(pending) : <Map<String, String>>[];
      pending.clear();
      chat.msgs.add(Msg('user', text, atts: atts));
      if (chat.msgs.length == 1) {
        final tt = text.isEmpty ? (atts.isNotEmpty ? atts.first['name']! : 'New chat') : text;
        chat.title = tt.length > 32 ? tt.substring(0, 32) : tt;
      }
      chat.updated = DateTime.now().millisecondsSinceEpoch;
      _stick = true;
    });
    _scrollDown(force: true);
    await _run(chat);
  }

  Future<void> _run(Chat chat) async {
    final m = Msg('assistant', '');
    setState(() {
      chat.msgs.add(m);
      busy = true;
      _stop = false;
    });
    _scrollDown(force: true);
    final hist = chat.msgs.where((x) => x != m && !x.error && (x.content.isNotEmpty || x.atts.isNotEmpty)).toList();
    final history = hist.length > 20 ? hist.sublist(hist.length - 20) : hist;
    _client = http.Client();
    try {
      final lastUserIdx = history.lastIndexWhere((x) => x.role == 'user');
      final apiMsgs = <Map<String, dynamic>>[];
      for (var i = 0; i < history.length; i++) {
        apiMsgs.add({'role': history[i].role, 'content': await _apiContent(history[i], i == lastUserIdx)});
      }
      final req = http.Request('POST', Uri.parse(url))
        ..headers.addAll(apiHeaders())
        ..body = jsonEncode({
          'model': chat.model,
          'system': _systemFor(chat),
          'temperature': AppSettings.temp,
          'stream': true,
          'messages': apiMsgs,
        });
      final res = await _client!.send(req).timeout(const Duration(seconds: 60));
      final ct = res.headers['content-type'] ?? '';
      final used = res.headers['x-model-used'];
      if (used != null) m.via = used;
      if (!ct.contains('text/event-stream')) {
        final body = await res.stream.bytesToString();
        var text = body;
        try {
          text = (jsonDecode(body)['reply'] ?? body).toString();
        } catch (_) {}
        m.content = text;
        m.error = true;
      } else {
        await for (final line in res.stream.transform(utf8.decoder).transform(const LineSplitter())) {
          if (!line.startsWith('data:')) continue;
          final d = line.substring(5).trim();
          if (d == '[DONE]') break;
          try {
            final delta = jsonDecode(d)['choices']?[0]?['delta']?['content'];
            if (delta is String && delta.isNotEmpty) {
              m.content += delta;
              if (mounted) setState(() {});
              _scrollDown();
            }
          } catch (_) {}
        }
      }
    } catch (e) {
      if (!_stop) {
        m.error = true;
        m.content = m.content.isEmpty ? 'Error: $e' : '${m.content}\n\n[Connection lost: $e]';
      }
    } finally {
      _client?.close();
      _client = null;
    }
    if (m.content.isEmpty) {
      if (_stop) {
        chat.msgs.remove(m);
      } else {
        m.error = true;
        m.content = 'Empty reply. Please retry.';
      }
    } else if (m.content.startsWith('Error:')) {
      m.error = true;
    }
    m.ts = DateTime.now().millisecondsSinceEpoch;
    chat.updated = m.ts;
    await _save();
    if (mounted) setState(() => busy = false);
    _scrollDown();
  }

  void _stopGen() {
    _stop = true;
    _client?.close();
  }

  Future<void> _regen(Chat c) async {
    if (busy) return;
    if (c.msgs.isNotEmpty && c.msgs.last.role == 'assistant') setState(() => c.msgs.removeLast());
    if (c.msgs.isEmpty || c.msgs.last.role != 'user') return;
    await _run(c);
  }

  void _edit(Chat c, int i) {
    if (busy) return;
    final t = c.msgs[i].content;
    setState(() => c.msgs.removeRange(i, c.msgs.length));
    ctrl.text = t;
    focus.requestFocus();
    _save();
  }

  // ---------- chat management ----------
  String _exportText(Chat c) {
    final b = StringBuffer('# ${c.title}\nModel: ${modelById(c.model).name} \n\n');
    for (final m in c.msgs) {
      b.writeln('${m.role == 'user' ? 'You' : 'AI'}:\n${m.content}\n');
    }
    return b.toString();
  }

  Future<void> _newChatTap() async {
    if (current != null && current!.msgs.isEmpty) return;
    final c = _newChat();
    setState(() {
      chats.insert(0, c);
      current = c;
      _stick = true;
    });
    await _save();
  }

  Future<void> _rename(Chat c) async {
    final t = TextEditingController(text: c.title);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(controller: t, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && t.text.trim().isNotEmpty) {
      setState(() => c.title = t.text.trim());
      await _save();
    }
  }

  Future<void> _delete(Chat c) async {
    if (!await _confirm('Delete chat?', 'This chat will be permanently deleted.')) return;
    await _tomb([c.id]);
    setState(() {
      chats.remove(c);
      if (chats.where((x) => !x.archived).isEmpty) chats.insert(0, _newChat());
      if (current == c) current = chats.firstWhere((x) => !x.archived);
    });
    await _save();
    _toast('Deleted');
  }

  void _archive(Chat c) {
    setState(() {
      c.archived = !c.archived;
      if (c.archived && current == c) {
        current = chats.firstWhere((x) => !x.archived, orElse: () {
          final n = _newChat();
          chats.insert(0, n);
          return n;
        });
      }
    });
    _save();
    _toast(c.archived ? 'Archived' : 'Unarchived');
  }

  Future<void> _clearAll() async {
    await _tomb(chats.map((x) => x.id).toList());
    final n = _newChat();
    setState(() {
      chats = [n];
      current = n;
    });
    await _save();
  }

  String _group(int ts) {
    final now = DateTime.now();
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    final diff = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (diff <= 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff <= 7) return 'Previous 7 Days';
    return 'Older';
  }

  Widget _badge(bool paid) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: (paid ? Colors.orange : Colors.green).withAlpha(45),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(paid ? 'PAID' : 'FREE',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: paid ? Colors.orange : Colors.green)),
      );

  void _pickModel(Chat c) {
    var q = '';
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(builder: (ctx, setS) {
        final all = [...modelList, ...freeModels]
            .where((m) => q.isEmpty || m.name.toLowerCase().contains(q) || m.id.toLowerCase().contains(q))
            .toList();
        final providers = <String>[];
        for (final m in all) {
          if (!providers.contains(m.provider)) providers.add(m.provider);
        }
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.75,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  onChanged: (v) => setS(() => q = v.toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search models (${freeModels.length} free)',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              Expanded(
                child: ListView(children: [
                  for (final p in providers) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                      child: Text(p, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    ),
                    for (final m in all.where((x) => x.provider == p))
                      ListTile(
                        selected: c.model == m.id,
                        title: Row(children: [Flexible(child: Text(m.name)), const SizedBox(width: 8), _badge(m.paid)]),
                        subtitle: m.desc.isEmpty ? null : Text(m.desc),
                        trailing: c.model == m.id ? const Icon(Icons.check) : null,
                        onTap: () {
                          setState(() => c.model = m.id);
                          _save();
                          Navigator.pop(ctx);
                        },
                      ),
                  ],
                ]),
              ),
            ]),
          ),
        );
      }),
    );
  }

  // ---------- UI pieces ----------
  Widget _hdr(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 11, letterSpacing: 1.2, color: Colors.grey, fontWeight: FontWeight.w600)),
      );

  Widget _tile(Chat x) => ListTile(
        dense: true,
        selected: x == current,
        selectedTileColor: Theme.of(context).colorScheme.secondary.withAlpha(28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: x.pinned ? const Icon(Icons.push_pin, size: 16) : null,
        horizontalTitleGap: 4,
        title: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: () {
          setState(() {
            current = x;
            _stick = true;
          });
          Navigator.pop(context);
          _scrollDown(force: true);
        },
        trailing: PopupMenuButton<String>(
          icon: const Icon(Icons.more_horiz, size: 18),
          onSelected: (v) {
            if (v == 'pin') {
              setState(() => x.pinned = !x.pinned);
              _save();
            }
            if (v == 'rename') _rename(x);
            if (v == 'archive') _archive(x);
            if (v == 'move') _moveToProject(x);
            if (v == 'export') _copy(_exportText(x), 'Conversation copied');
            if (v == 'delete') _delete(x);
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'pin', child: Text(x.pinned ? 'Unpin' : 'Pin')),
            const PopupMenuItem(value: 'rename', child: Text('Rename')),
            const PopupMenuItem(value: 'move', child: Text('Move to project')),
            PopupMenuItem(value: 'archive', child: Text(x.archived ? 'Unarchive' : 'Archive')),
            const PopupMenuItem(value: 'export', child: Text('Export (copy)')),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      );

  List<Widget> _chatTiles() {
    final q = query.toLowerCase();
    final list = chats
        .where((c) =>
            !c.archived && c.projectId == null &&
            (q.isEmpty || c.title.toLowerCase().contains(q) || c.msgs.any((m) => m.content.toLowerCase().contains(q))))
        .toList()
      ..sort((a, b) => b.updated.compareTo(a.updated));
    final out = <Widget>[];
    final pinned = list.where((c) => c.pinned).toList();
    if (pinned.isNotEmpty) {
      out.add(_hdr('Pinned'));
      out.addAll(pinned.map(_tile));
    }
    String? last;
    for (final c in list.where((c) => !c.pinned)) {
      final g = _group(c.updated);
      if (g != last) {
        out.add(_hdr(g));
        last = g;
      }
      out.add(_tile(c));
    }
    if (out.isEmpty) out.add(const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No chats yet'))));
    return out;
  }

  Widget _iconBtn(IconData i, String tip, VoidCallback f, {bool on = false}) => IconButton(
        icon: Icon(i, size: 17),
        tooltip: tip,
        onPressed: f,
        visualDensity: VisualDensity.compact,
        color: on ? Theme.of(context).colorScheme.primary : null,
      );

  Widget _msgTile(Chat c, int i) {
    final m = c.msgs[i];
    final cs = Theme.of(context).colorScheme;
    final me = m.role == 'user';
    final last = i == c.msgs.length - 1;
    final streaming = busy && last && !me;
    final time = TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(m.ts)).format(context);
    final small = TextStyle(fontSize: 11, color: cs.onSurfaceVariant);

    if (me) {
      return Align(
        alignment: Alignment.centerRight,
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (m.atts.isNotEmpty) _attWrap(m),
          if (m.content.isNotEmpty) Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(4),
              ),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: SelectableText(m.content, style: TextStyle(fontSize: 15.5, height: 1.45, color: cs.onSurface)),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(time, style: small),
            _iconBtn(Icons.edit_outlined, 'Edit & resend', () => _edit(c, i)),
            _iconBtn(Icons.copy, 'Copy', () => _copy(m.content)),
          ]),
        ]),
      );
    }

    final serif = TextStyle(fontFamily: 'serif', color: cs.onSurface, height: 1.35);
    final style = MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: TextStyle(fontFamily: 'serif', fontSize: 16.5, height: 1.6, color: cs.onSurface),
      h1: serif.copyWith(fontSize: 23, fontWeight: FontWeight.w700),
      h2: serif.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
      h3: serif.copyWith(fontSize: 17.5, fontWeight: FontWeight.w700),
      strong: const TextStyle(fontWeight: FontWeight.w700),
      a: TextStyle(color: cs.secondary, decoration: TextDecoration.underline),
      listBullet: TextStyle(color: cs.secondary, fontSize: 16),
      blockquote: TextStyle(fontFamily: 'serif', fontStyle: FontStyle.italic, color: cs.onSurfaceVariant),
      blockquoteDecoration: BoxDecoration(border: Border(left: BorderSide(color: cs.secondary, width: 3))),
      horizontalRuleDecoration: BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant))),
      code: TextStyle(fontFamily: 'monospace', fontSize: 13.5, backgroundColor: cs.surfaceContainerHighest),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Icon(Icons.auto_awesome, size: 14, color: cs.secondary),
            const SizedBox(width: 6),
            Text(appName,
                style: TextStyle(fontFamily: 'serif', fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: cs.onSurfaceVariant)),
          ]),
        ),
        if (m.content.isEmpty && streaming)
          const _Dots()
        else if (m.error)
          Text(m.content, style: TextStyle(color: cs.error))
        else
          MarkdownBody(
            data: m.content + (streaming ? ' ▍' : ''),
            selectable: !streaming,
            styleSheet: style,
            builders: {'pre': CodeBlockBuilder(_copy)},
          ),
        if (!streaming)
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(time, style: small),
            if (m.via.isNotEmpty && m.via != c.model) Text('  ·  via ${modelById(m.via).name}', style: small),
            if (m.error && last) TextButton.icon(onPressed: () => _regen(c), icon: const Icon(Icons.refresh, size: 16), label: const Text('Retry')),
            if (!m.error) ...[
              _iconBtn(Icons.copy, 'Copy response', () => _copy(m.content, 'Response copied')),
              PopupMenuButton<String>(
                icon: const Icon(Icons.download_outlined, size: 17),
                tooltip: 'Export as file',
                onSelected: (f) => _export(m, f),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'pdf', child: Text('PDF')),
                  PopupMenuItem(value: 'docx', child: Text('Word (DOCX)')),
                  PopupMenuItem(value: 'txt', child: Text('Text (TXT)')),
                ],
              ),
              _iconBtn(m.rating == 1 ? Icons.thumb_up : Icons.thumb_up_outlined, 'Like', () {
                setState(() => m.rating = m.rating == 1 ? 0 : 1);
                _save();
              }, on: m.rating == 1),
              _iconBtn(m.rating == -1 ? Icons.thumb_down : Icons.thumb_down_outlined, 'Dislike', () {
                setState(() => m.rating = m.rating == -1 ? 0 : -1);
                _save();
              }, on: m.rating == -1),
              if (last) _iconBtn(Icons.refresh, 'Regenerate', () => _regen(c)),
              if (last)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_horiz, size: 18),
                  tooltip: 'More',
                  onSelected: (k) => send(quickActions[k]),
                  itemBuilder: (_) => quickActions.keys.map((k) => PopupMenuItem(value: k, child: Text(k))).toList(),
                ),
            ],
          ]),
      ]),
    );
  }

  Widget _welcome() {
    final cs = Theme.of(context).colorScheme;
    const ideas = ['Write a short story', 'Build a simple calculator in Python', 'Draft a polite email in Bangla', 'Explain AI in simple words'];
    const icons = [Icons.edit_note, Icons.code, Icons.mail_outline, Icons.lightbulb_outline];
    final w = (MediaQuery.of(context).size.width - 48 - 12) / 2;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.auto_awesome, size: 30, color: cs.secondary),
          const SizedBox(height: 14),
          const Text('What can I help with?',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'serif', fontSize: 28, fontWeight: FontWeight.w600, height: 1.2)),
          const SizedBox(height: 12),
          Container(width: 48, height: 2, color: cs.secondary),
          const SizedBox(height: 10),
          Text('Ask in Bangla or English', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14)),
          const SizedBox(height: 26),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: List.generate(ideas.length, (i) {
              return SizedBox(
                width: w,
                child: Container(
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => send(ideas[i]),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(icons[i], size: 20, color: cs.secondary),
                          const SizedBox(height: 10),
                          Text(ideas[i], style: const TextStyle(fontSize: 13.5, height: 1.3)),
                        ]),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ]),
      ),
    );
  }

  Widget _composer(Chat c) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: focus.hasFocus ? cs.secondary : cs.outlineVariant, width: focus.hasFocus ? 1.5 : 1),
            boxShadow: [BoxShadow(color: Colors.black.withAlpha(20), blurRadius: 18, offset: const Offset(0, 4))],
          ),
          child: Column(children: [
            if (pending.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6, top: 4),
                child: SizedBox(
                  height: 68,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: pending
                        .map((a) => Padding(
                              padding: const EdgeInsets.only(right: 10, top: 4),
                              child: Stack(clipBehavior: Clip.none, children: [
                                a['kind'] == 'image'
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.file(File(a['path']!), width: 64, height: 64, fit: BoxFit.cover),
                                      )
                                    : Container(
                                        width: 120,
                                        height: 64,
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
                                        child: Row(children: [
                                          const Icon(Icons.description, size: 18),
                                          const SizedBox(width: 4),
                                          Expanded(child: Text(a['name']!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11))),
                                        ]),
                                      ),
                                Positioned(
                                  top: -6,
                                  right: -6,
                                  child: GestureDetector(
                                    onTap: () => setState(() => pending.remove(a)),
                                    child: const CircleAvatar(radius: 10, child: Icon(Icons.close, size: 12)),
                                  ),
                                ),
                              ]),
                            ))
                        .toList(),
                  ),
                ),
              ),
            Focus(
              onKeyEvent: (n, e) {
                if (e is KeyDownEvent &&
                    e.logicalKey == LogicalKeyboardKey.enter &&
                    !HardwareKeyboard.instance.isShiftPressed) {
                  send();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: ctrl,
                focusNode: focus,
                minLines: 1,
                maxLines: 6,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'Message ${appName}', border: InputBorder.none),
              ),
            ),
            Row(children: [
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                tooltip: 'Attach',
                onPressed: _attachMenu,
                visualDensity: VisualDensity.compact,
              ),
              Flexible(
                child: ActionChip(
                  avatar: const Icon(Icons.memory, size: 16),
                  label: Text(modelById(c.model).name, overflow: TextOverflow.ellipsis),
                  onPressed: () => _pickModel(c),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const Spacer(),
              if (ctrl.text.length > 200) Text('${ctrl.text.length}', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              const SizedBox(width: 6),
              busy
                  ? IconButton.filled(onPressed: _stopGen, icon: const Icon(Icons.stop), tooltip: 'Stop')
                  : IconButton.filled(onPressed: () => send(), icon: const Icon(Icons.arrow_upward), tooltip: 'Send'),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ready || current == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_user == null) {
      return LoginPage(onGoogle: _signIn);
    }
    final c = current!;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'serif', fontSize: 17, fontWeight: FontWeight.w600)),
          Text(modelById(c.model).name, style: const TextStyle(fontSize: 11, letterSpacing: 0.4, color: Colors.grey)),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.edit_square), tooltip: 'New chat', onPressed: _newChatTap),
        ],
        bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1)),
      ),
      drawer: _drawer(c),
      body: Column(children: [
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            c.msgs.isEmpty
                ? _welcome()
                : ListView.builder(
                    controller: sc,
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                    itemCount: c.msgs.length,
                    itemBuilder: (_, i) => _msgTile(c, i),
                  ),
            if (_showJump && c.msgs.isNotEmpty)
              Positioned(
                right: 16,
                bottom: 8,
                child: FloatingActionButton.small(
                  heroTag: 'jump',
                  elevation: 2,
                  onPressed: () {
                    _stick = true;
                    _scrollDown(force: true);
                    setState(() => _showJump = false);
                  },
                  child: const Icon(Icons.arrow_downward),
                ),
              ),
          ]),
        ),
        _composer(c),
      ]),
    );
  }
}

class SettingsPage extends StatefulWidget {
  final Future<void> Function() onClearAll;
  final VoidCallback onExportAll;
  final VoidCallback onSignIn;
  final Future<void> Function() onSignOut;
  final VoidCallback onSync;
  final VoidCallback onProfileChanged;
  final VoidCallback onCheckUpdate;
  final VoidCallback onOpenArchived;
  const SettingsPage({
    super.key,
    required this.onClearAll,
    required this.onExportAll,
    required this.onSignIn,
    required this.onSignOut,
    required this.onSync,
    required this.onProfileChanged,
    required this.onCheckUpdate,
    required this.onOpenArchived,
  });
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String ver = '';
  final _instr = TextEditingController(text: AppSettings.instructions);
  final _memCtrl = TextEditingController();
  StreamSubscription? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _profileTouch() {
    AppSettings.profileUpdated = DateTime.now().millisecondsSinceEpoch;
    AppSettings.save();
    widget.onProfileChanged();
  }

  @override
  void initState() {
    super.initState();
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      if (mounted) setState(() {});
    });
    PackageInfo.fromPlatform().then((i) {
      if (mounted) setState(() => ver = '${i.version} (build ${i.buildNumber})');
    });
  }

  Widget _sec(String t) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(t.toUpperCase(), style: TextStyle(fontSize: 12, letterSpacing: 1.3, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.secondary)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _sec('Account & cloud sync'),
        Builder(builder: (_) {
          final u = Supabase.instance.client.auth.currentUser;
          if (u == null) {
            return ListTile(
              leading: const Icon(Icons.login),
              title: const Text('Sign in with Google'),
              subtitle: const Text('Your chats are saved and synced to the cloud'),
              onTap: widget.onSignIn,
            );
          }
          return Column(children: [
            ListTile(leading: const Icon(Icons.account_circle), title: Text(u.email ?? 'Signed in'), subtitle: const Text('Cloud sync on')),
            ListTile(leading: const Icon(Icons.sync), title: const Text('Sync now'), onTap: widget.onSync),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: () async {
                await widget.onSignOut();
                if (mounted) setState(() {});
              },
            ),
          ]);
        }),
        _sec('Personalization'),
        TextField(
          controller: _instr,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Custom instructions',
            hintText: 'e.g. I speak Bangla, keep answers short',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) {
            AppSettings.instructions = v;
            _profileTouch();
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Memory'),
          subtitle: const Text('Say "remember: ..." in a chat and the AI will keep it in mind'),
          value: AppSettings.memoryOn,
          onChanged: (v) {
            setState(() => AppSettings.memoryOn = v);
            AppSettings.save();
          },
        ),
        for (var i = 0; i < AppSettings.memory.length; i++)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(AppSettings.memory[i]),
            trailing: IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: () {
                setState(() => AppSettings.memory.removeAt(i));
                _profileTouch();
              },
            ),
          ),
        TextField(
          controller: _memCtrl,
          decoration: const InputDecoration(hintText: 'Add a memory and press Enter', isDense: true),
          onSubmitted: (v) {
            final t = v.trim();
            if (t.isEmpty || AppSettings.memory.length >= 50) return;
            setState(() => AppSettings.memory.add(t.length > 300 ? t.substring(0, 300) : t));
            _memCtrl.clear();
            _profileTouch();
          },
        ),
        _sec('Appearance'),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('System')),
            ButtonSegment(value: ThemeMode.light, label: Text('Light')),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
          ],
          selected: {AppSettings.theme},
          onSelectionChanged: (s) {
            AppSettings.theme = s.first;
            AppSettings.themeNotifier.value = s.first;
            AppSettings.save();
            setState(() {});
          },
        ),
        _sec('Default model'),
        DropdownButtonFormField<String>(
          initialValue: modelList.any((m) => m.id == AppSettings.model) ? AppSettings.model : 'auto',
          decoration: const InputDecoration(labelText: 'Model'),
          items: modelList
              .map((m) => DropdownMenuItem(value: m.id, child: Text('${m.name} (${m.provider}, ${m.paid ? 'paid' : 'free'})')))
              .toList(),
          onChanged: (v) {
            if (v == null) return;
            setState(() => AppSettings.model = v);
            AppSettings.save();
          },
        ),
        _sec('Response'),
        Text('Temperature: ${AppSettings.temp.toStringAsFixed(1)}  (lower = focused, higher = creative)'),
        Slider(
          value: AppSettings.temp,
          min: 0,
          max: 1.5,
          divisions: 15,
          onChanged: (v) => setState(() => AppSettings.temp = v),
          onChangeEnd: (_) => AppSettings.save(),
        ),
        _sec('App'),
        ListTile(
          leading: const Icon(Icons.archive_outlined),
          title: const Text('Archived chats'),
          onTap: widget.onOpenArchived,
        ),
        ListTile(
          leading: const Icon(Icons.system_update),
          title: const Text('Check for updates'),
          onTap: widget.onCheckUpdate,
        ),
        _sec('Data'),
        ListTile(
          leading: const Icon(Icons.copy_all),
          title: const Text('Export all chats (copy)'),
          onTap: widget.onExportAll,
        ),
        ListTile(
          leading: const Icon(Icons.delete_forever, color: Colors.red),
          title: const Text('Clear all conversations'),
          onTap: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Clear all?'),
                content: const Text('All chats will be deleted and cannot be recovered.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Clear')),
                ],
              ),
            );
            if (ok == true) {
              await widget.onClearAll();
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('All cleared')));
            }
          },
        ),
        _sec('API usage'),
        const Text('Usage cannot be shown in the app. Check console.groq.com and openrouter.ai/activity.'),
        _sec('About'),
        ListTile(leading: const Icon(Icons.info_outline), title: const Text('Version'), subtitle: Text(ver)),
      ]),
    );
  }
}
