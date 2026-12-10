import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:http/http.dart' as http;
import 'package:markdown/markdown.dart' as md;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

// Function-er PROVIDERS list-er shathe mil rakhben
const modelList = <ModelInfo>[
  ModelInfo('auto', 'Auto', 'Auto', false, 'Message dekhe shobcheye bhalo FREE model nijei bechhe nay (kokhono paid na)'),
  ModelInfo('openai/gpt-oss-120b', 'GPT-OSS 120B', 'Groq', false, 'Smartest free model, shob kaje bhalo'),
  ModelInfo('openai/gpt-oss-20b', 'GPT-OSS 20B', 'Groq', false, 'Choto ar fast'),
  ModelInfo('cognitivecomputations/dolphin-mistral-24b-venice-edition', 'Venice Uncensored', 'OpenRouter', true,
      'Paid: OpenRouter credit lagbe. Kom restricted'),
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

const personas = <String, String>{
  'Bondhu':
      'Tumi user-er ekjon close bondhu. Natural, casual ar mojar vabe kotha bolo, robot-er moto formal na. Boro lekha, heading ba bullet point use korbe na jotokkhon na dorkar hoy. User jei bhashay (Bangla, Banglish ba English) likhbe sei bhashay-i uttor dao. Reply chhoto ar manusher moto rakho.',
  'Teacher':
      'Tumi ekjon dhoirjoshil shikkhok. Jinis step by step, sohoj bhashay, example diye bojhao. User jei bhashay likhbe sei bhashay-i uttor dao.',
  'Story writer':
      'Tumi ekjon creative story writer. User-er idea niye bibid, jibonto ar sundor golpo likho. User-er bhashay-i likho.',
  'Coder':
      'You are an expert programmer. Give correct, concise code with short explanations. Use code blocks. Reply in the language the user writes.',
  'Normal':
      'You are a helpful assistant. Reply in the same language the user writes (Bangla, Banglish or English).',
};

const quickActions = <String, String>{
  'Continue': 'Continue from where you stopped.',
  'Explain': 'Explain your last response in simple words.',
  'Summarize': 'Summarize your last response briefly.',
  'Rewrite': 'Rewrite your last response with better wording.',
  'Shorter': 'Make your last response shorter.',
  'Longer': 'Make your last response longer and more detailed.',
  'Translate': 'Translate your last response to Bangla. If it is already Bangla, translate it to English.',
};

class AppSettings {
  static ThemeMode theme = ThemeMode.system;
  static String model = modelList.first.id;
  static String mode = 'Bondhu';
  static double temp = 0.8;
  static String custom = '';
  static String instructions = '';
  static List<String> memory = [];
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
    await p.setInt('profUpd', profileUpdated);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.load();
  await Supabase.initialize(url: 'https://ydhsxmhbfhuujkeqwuel.supabase.co', anonKey: anonKey);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: AppSettings.themeNotifier,
        builder: (_, mode, __) => MaterialApp(
          title: 'My AI Chat',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF3D7A6E), brightness: Brightness.light),
          darkTheme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF3D7A6E), brightness: Brightness.dark),
          home: const ChatPage(),
        ),
      );
}

// ---------------- Auto update (GitHub Releases) ----------------
class Updater {
  static void _toast(BuildContext c, String t) {
    if (!c.mounted) return;
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));
  }

  static Future<void> check(BuildContext context, {bool manual = false}) async {
    try {
      final info = await PackageInfo.fromPlatform();
      final cur = int.tryParse(info.buildNumber) ?? 0;
      final r = await http
          .get(
            Uri.parse('https://api.github.com/repos/$updateRepo/releases/latest'),
            headers: {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) {
        if (manual) _toast(context, 'Update check failed (${r.statusCode}). Repo public ache to?');
        return;
      }
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      final tag = (j['tag_name'] ?? '').toString();
      final latest = int.tryParse(tag.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      String? apkUrl;
      for (final a in (j['assets'] as List? ?? [])) {
        final name = (a['name'] ?? '').toString();
        if (name.endsWith('.apk')) {
          apkUrl = a['browser_download_url']?.toString();
          break;
        }
      }
      if (latest <= cur || apkUrl == null) {
        if (manual) _toast(context, 'Apni latest version-e achen (build $cur)');
        return;
      }
      final notes = (j['body'] ?? '').toString().trim();
      if (!context.mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Notun update ache'),
          content: Text('Build $cur → $latest${notes.isEmpty ? '' : '\n\n$notes'}'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Pore')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Update')),
          ],
        ),
      );
      if (go == true && context.mounted) await _download(context, apkUrl);
    } catch (e) {
      if (manual) _toast(context, 'Update check error: $e');
    }
  }

  static Future<void> _download(BuildContext context, String apkUrl) async {
    final progress = ValueNotifier<double?>(null);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Download hocche...'),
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
        _toast(context, 'Install permission din, tarpor abar Update chapun. (${result.message})');
      }
    } catch (e) {
      if (context.mounted) Navigator.pop(context);
      _toast(context, 'Download error: $e');
    }
  }
}

class Msg {
  String role;
  String content;
  int ts;
  bool error;
  int rating;
  String via;
  Msg(this.role, this.content, {int? ts, this.error = false, this.rating = 0, this.via = ''})
      : ts = ts ?? DateTime.now().millisecondsSinceEpoch;
  Map<String, dynamic> toJson() =>
      {'role': role, 'content': content, 'ts': ts, 'error': error, 'rating': rating, 'via': via};
  factory Msg.fromJson(Map j) => Msg(j['role'] as String, j['content'] as String,
      ts: j['ts'] as int?, error: (j['error'] ?? false) as bool, rating: (j['rating'] ?? 0) as int, via: (j['via'] ?? '') as String);
}

class Chat {
  String id, title, model, persona;
  List<Msg> msgs;
  int updated;
  bool pinned, archived;
  Chat({
    required this.id,
    this.title = 'New chat',
    required this.model,
    this.persona = 'Bondhu',
    List<Msg>? msgs,
    int? updated,
    this.pinned = false,
    this.archived = false,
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
              child: Opacity(opacity: o, child: const CircleAvatar(radius: 4)),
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
        Future.delayed(const Duration(seconds: 1), () => syncNow(manual: true));
      }
    });
    sc.addListener(() {
      if (sc.hasClients) _stick = sc.position.maxScrollExtent - sc.position.pixels < 120;
    });
    _load();
    _loadFreeModels();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) Updater.check(context);
      });
    });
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
    if (mounted) setState(() {});
    _toast('Signed out (chat phone-e thakbe)');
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
        AppSettings.profileUpdated = rpu;
        await AppSettings.save();
      } else if (AppSettings.profileUpdated > rpu) {
        await _sb.from('profiles').upsert({
          'user_id': u.id,
          'updated_at': AppSettings.profileUpdated,
          'instructions': AppSettings.instructions,
          'memory': AppSettings.memory,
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
    var s = c.persona == 'Custom'
        ? (AppSettings.custom.isEmpty ? personas['Normal']! : AppSettings.custom)
        : (personas[c.persona] ?? personas['Normal']!);
    if (AppSettings.instructions.trim().isNotEmpty) {
      s += '\n\nUser-er custom instructions:\n${AppSettings.instructions.trim()}';
    }
    if (AppSettings.memoryOn && AppSettings.memory.isNotEmpty) {
      s += '\n\nUser-er bishoye ja mone rakhte hobe:\n${AppSettings.memory.map((m) => '- $m').join('\n')}';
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
    if (text.isEmpty || busy || current == null) return;
    final chat = current!;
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
        _toast('Memory-te rakha holo');
      }
    }
    if (override == null) ctrl.clear();
    setState(() {
      chat.msgs.add(Msg('user', text));
      if (chat.msgs.length == 1) chat.title = text.length > 32 ? text.substring(0, 32) : text;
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
    final hist = chat.msgs.where((x) => x != m && !x.error && x.content.isNotEmpty).toList();
    final history = hist.length > 20 ? hist.sublist(hist.length - 20) : hist;
    _client = http.Client();
    try {
      final req = http.Request('POST', Uri.parse(url))
        ..headers.addAll(apiHeaders())
        ..body = jsonEncode({
          'model': chat.model,
          'system': _systemFor(chat),
          'temperature': AppSettings.temp,
          'stream': true,
          'messages': history.map((x) => {'role': x.role, 'content': x.content}).toList(),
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
        m.content = m.content.isEmpty ? 'Error: $e' : '${m.content}\n\n[Connection kete geche: $e]';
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
        m.content = 'Khali reply ashlo. Retry korun.';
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
    final b = StringBuffer('# ${c.title}\nModel: ${modelById(c.model).name} | Mode: ${c.persona}\n\n');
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
    if (!await _confirm('Delete chat?', '"${c.title}" permanently muche jabe.')) return;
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

  Future<bool> _editCustom() async {
    final t = TextEditingController(text: AppSettings.custom);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Custom mode'),
        content: TextField(
          controller: t,
          maxLines: 6,
          decoration: const InputDecoration(hintText: 'AI ke ki hisebe kotha bolte bolben likhun...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      AppSettings.custom = t.text.trim();
      await AppSettings.save();
      return true;
    }
    return false;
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
        child: Text(t, style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600)),
      );

  Widget _tile(Chat x) => ListTile(
        dense: true,
        selected: x == current,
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
            if (v == 'export') _copy(_exportText(x), 'Conversation copied');
            if (v == 'delete') _delete(x);
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'pin', child: Text(x.pinned ? 'Unpin' : 'Pin')),
            const PopupMenuItem(value: 'rename', child: Text('Rename')),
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
            c.archived == showArchived &&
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
    if (out.isEmpty) out.add(const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Kono chat nai'))));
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
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
            decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(18)),
            child: SelectableText(m.content, style: TextStyle(fontSize: 15, color: cs.onPrimaryContainer)),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(time, style: small),
            _iconBtn(Icons.edit_outlined, 'Edit & resend', () => _edit(c, i)),
            _iconBtn(Icons.copy, 'Copy', () => _copy(m.content)),
          ]),
        ]),
      );
    }

    final style = MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: const TextStyle(fontSize: 15.5, height: 1.5),
      code: TextStyle(fontFamily: 'monospace', fontSize: 13.5, backgroundColor: cs.surfaceContainerHighest),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
            if (m.via.isNotEmpty && c.model == 'auto') Text('  ·  via ${modelById(m.via).name}', style: small),
            if (m.error && last) TextButton.icon(onPressed: () => _regen(c), icon: const Icon(Icons.refresh, size: 16), label: const Text('Retry')),
            if (!m.error) ...[
              _iconBtn(Icons.copy, 'Copy response', () => _copy(m.content, 'Response copied')),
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
    const ideas = ['Ekta chhoto golpo likho', 'Python-e simple calculator banao', 'Bangla-te ekta email likhe dao', 'AI ki, sohoj bhashay bojhao'];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.auto_awesome, size: 40, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 12),
          const Text('Ki jante chan?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: ideas.map((t) => ActionChip(label: Text(t), onPressed: () => send(t))).toList(),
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
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: focus.hasFocus ? cs.primary : cs.outlineVariant, width: focus.hasFocus ? 1.5 : 1),
          ),
          child: Column(children: [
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
                decoration: const InputDecoration(hintText: 'Message likhun...', border: InputBorder.none),
              ),
            ),
            Row(children: [
              Flexible(
                child: ActionChip(
                  avatar: const Icon(Icons.memory, size: 16),
                  label: Text(modelById(c.model).name, overflow: TextOverflow.ellipsis),
                  onPressed: () => _pickModel(c),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'Custom' && !await _editCustom()) return;
                  setState(() => c.persona = v);
                  _save();
                },
                itemBuilder: (_) => [...personas.keys, 'Custom']
                    .map((k) => CheckedPopupMenuItem<String>(value: k, checked: c.persona == k, child: Text(k)))
                    .toList(),
                child: Chip(
                  avatar: const Icon(Icons.tune, size: 16),
                  label: Text(c.persona),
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
    final c = current!;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
          Text('${modelById(c.model).name} · ${c.persona}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.add_comment_outlined), tooltip: 'New chat', onPressed: _newChatTap),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('New chat'),
              onTap: () {
                Navigator.pop(context);
                _newChatTap();
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextField(
                onChanged: (v) => setState(() => query = v),
                decoration: InputDecoration(
                  hintText: 'Search chats',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Archived'),
              value: showArchived,
              onChanged: (v) => setState(() => showArchived = v),
            ),
            Expanded(child: ListView(children: _chatTiles())),
            const Divider(height: 1),
            Builder(builder: (_) {
              final u = _user;
              return ListTile(
                dense: true,
                leading: Icon(u == null ? Icons.login : Icons.cloud_done),
                title: Text(u == null ? 'Sign in with Google' : (u.email ?? 'Signed in'), maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: u == null ? const Text('Cloud sync on korte') : Text(_syncing ? 'Syncing...' : (_lastSync.isEmpty ? 'Tap to sync' : 'Synced $_lastSync')),
                onTap: () {
                  if (u == null) {
                    Navigator.pop(context);
                    _signIn();
                  } else {
                    syncNow(manual: true);
                  }
                },
              );
            }),
            ListTile(
              leading: const Icon(Icons.system_update),
              title: const Text('Check for update'),
              onTap: () {
                Navigator.pop(context);
                Updater.check(context, manual: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Settings'),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SettingsPage(
                      onClearAll: _clearAll,
                      onSignIn: _signIn,
                      onSignOut: _signOut,
                      onSync: () => syncNow(manual: true),
                      onProfileChanged: _scheduleSync,
                      onExportAll: () => _copy(chats.map(_exportText).join('\n-----\n'), 'All chats copied'),
                    ),
                  ),
                );
                if (mounted) setState(() {});
              },
            ),
          ]),
        ),
      ),
      body: Column(children: [
        Expanded(
          child: c.msgs.isEmpty
              ? _welcome()
              : ListView.builder(
                  controller: sc,
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                  itemCount: c.msgs.length,
                  itemBuilder: (_, i) => _msgTile(c, i),
                ),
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
  const SettingsPage({
    super.key,
    required this.onClearAll,
    required this.onExportAll,
    required this.onSignIn,
    required this.onSignOut,
    required this.onSync,
    required this.onProfileChanged,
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
        child: Text(t, style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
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
              subtitle: const Text('Chat history cloud-e save o sync hobe'),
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
            hintText: 'jemon: ami Bangla-te kotha boli, chhoto uttor dao',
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
          subtitle: const Text('"remember: ..." ba "mone rakho: ..." likhle AI mone rakhbe'),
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
          decoration: const InputDecoration(hintText: 'Notun memory jog korun, Enter chapun', isDense: true),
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
        _sec('Defaults for new chats'),
        DropdownButtonFormField<String>(
          value: modelList.any((m) => m.id == AppSettings.model) ? AppSettings.model : 'auto',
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
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: personas.containsKey(AppSettings.mode) || AppSettings.mode == 'Custom' ? AppSettings.mode : 'Bondhu',
          decoration: const InputDecoration(labelText: 'Chat mode'),
          items: [...personas.keys, 'Custom'].map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
          onChanged: (v) {
            if (v == null) return;
            setState(() => AppSettings.mode = v);
            AppSettings.save();
          },
        ),
        _sec('Response'),
        Text('Temperature: ${AppSettings.temp.toStringAsFixed(1)}  (kom = focused, beshi = creative)'),
        Slider(
          value: AppSettings.temp,
          min: 0,
          max: 1.5,
          divisions: 15,
          onChanged: (v) => setState(() => AppSettings.temp = v),
          onChangeEnd: (_) => AppSettings.save(),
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
                content: const Text('Shob chat muche jabe, ferot ana jabe na.'),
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
        const Text('Usage info app theke dekha jay na. Groq: console.groq.com, OpenRouter: openrouter.ai/activity e dekhun.'),
        _sec('About'),
        ListTile(leading: const Icon(Icons.info_outline), title: const Text('Version'), subtitle: Text(ver)),
      ]),
    );
  }
}
