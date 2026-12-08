import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const url = 'https://ydhsxmhbfhuujkeqwuel.supabase.co/functions/v1/chat';
const anonKey = 'sb_publishable_WyQLAIpx1JQR5aagkJJr5g_qTDMJllP';

// Auto-update: GitHub repo (public hote hobe) jekhane Releases-e APK upload hoy
const updateRepo = 'xddzir69/AI';

// Model selector list. Function-er PROVIDERS list-er shathe mil rakhben.
const models = <String, String>{
  'openai/gpt-oss-120b': 'GPT-OSS 120B (smart)',
  'openai/gpt-oss-20b': 'GPT-OSS 20B (fast)',
  'cognitivecomputations/dolphin-mistral-24b-venice-edition':
      'Venice Uncensored (paid, cheap)',
};

// Personality list. Nijer moto bodle nite paren.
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

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'My AI Chat',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        home: const ChatPage(),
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
  Msg(this.role, this.content);
  Map<String, dynamic> toJson() => {'role': role, 'content': content};
  factory Msg.fromJson(Map j) => Msg(j['role'] as String, j['content'] as String);
}

class Chat {
  String id;
  String title;
  String model;
  String persona;
  List<Msg> msgs;
  int updated;
  Chat({
    required this.id,
    this.title = 'New chat',
    required this.model,
    this.persona = 'Bondhu',
    List<Msg>? msgs,
    int? updated,
  })  : msgs = msgs ?? [],
        updated = updated ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'model': model,
        'persona': persona,
        'updated': updated,
        'msgs': msgs.map((m) => m.toJson()).toList(),
      };

  factory Chat.fromJson(Map j) => Chat(
        id: j['id'] as String,
        title: (j['title'] ?? 'New chat') as String,
        model: (j['model'] ?? models.keys.first) as String,
        persona: (j['persona'] ?? 'Bondhu') as String,
        updated: j['updated'] as int?,
        msgs: ((j['msgs'] ?? []) as List).map((e) => Msg.fromJson(e as Map)).toList(),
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
  List<Chat> chats = [];
  Chat? current;
  String customPrompt = '';
  bool busy = false;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) Updater.check(context);
      });
    });
  }

  Chat _newChat() => Chat(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        model: current?.model ?? models.keys.first,
        persona: current?.persona ?? 'Bondhu',
      );

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    customPrompt = p.getString('custom') ?? '';
    final raw = p.getString('chats');
    if (raw != null) {
      try {
        chats = (jsonDecode(raw) as List).map((e) => Chat.fromJson(e as Map)).toList();
      } catch (_) {}
    }
    if (chats.isEmpty) chats.add(_newChat());
    chats.sort((a, b) => b.updated.compareTo(a.updated));
    current = chats.first;
    if (mounted) setState(() => ready = true);
    _scrollDown();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('chats', jsonEncode(chats.map((c) => c.toJson()).toList()));
  }

  String _systemFor(Chat c) {
    if (c.persona == 'Custom') {
      return customPrompt.isEmpty ? personas['Normal']! : customPrompt;
    }
    return personas[c.persona] ?? personas['Normal']!;
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (sc.hasClients) sc.jumpTo(sc.position.maxScrollExtent);
    });
  }

  Future<void> send() async {
    final text = ctrl.text.trim();
    if (text.isEmpty || busy || current == null) return;
    final chat = current!;
    ctrl.clear();
    setState(() {
      chat.msgs.add(Msg('user', text));
      if (chat.msgs.length == 1) {
        chat.title = text.length > 30 ? text.substring(0, 30) : text;
      }
      chat.updated = DateTime.now().millisecondsSinceEpoch;
      busy = true;
    });
    _scrollDown();

    String reply;
    try {
      final history = chat.msgs.length > 20
          ? chat.msgs.sublist(chat.msgs.length - 20)
          : List<Msg>.from(chat.msgs);
      final r = await http
          .post(
            Uri.parse(url),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $anonKey',
            },
            body: jsonEncode({
              'model': chat.model,
              'system': _systemFor(chat),
              'messages': history.map((m) => m.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 90));
      final body = utf8.decode(r.bodyBytes);
      final data = jsonDecode(body);
      reply = (data['reply'] ?? 'Error: ${r.statusCode} $body').toString();
    } catch (e) {
      reply = 'Error: $e';
    }

    // typing effect
    final m = Msg('assistant', '');
    chat.msgs.add(m);
    var i = 0;
    while (i < reply.length) {
      i = min(i + 4, reply.length);
      m.content = reply.substring(0, i);
      if (!mounted) return;
      setState(() {});
      _scrollDown();
      await Future.delayed(const Duration(milliseconds: 12));
    }
    m.content = reply;
    chat.updated = DateTime.now().millisecondsSinceEpoch;
    await _save();
    if (mounted) setState(() => busy = false);
    _scrollDown();
  }

  Future<void> _newChatTap() async {
    final c = _newChat();
    setState(() {
      chats.insert(0, c);
      current = c;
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
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && t.text.trim().isNotEmpty) {
      setState(() => c.title = t.text.trim());
      await _save();
    }
  }

  Future<void> _delete(Chat c) async {
    setState(() {
      chats.remove(c);
      if (chats.isEmpty) chats.add(_newChat());
      if (current == c) current = chats.first;
    });
    await _save();
  }

  Future<bool> _editCustom() async {
    final t = TextEditingController(text: customPrompt);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Custom personality'),
        content: TextField(
          controller: t,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'AI ke ki hisebe kotha bolte bolben likhun...',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      customPrompt = t.text.trim();
      final p = await SharedPreferences.getInstance();
      await p.setString('custom', customPrompt);
      return true;
    }
    return false;
  }

  Widget _bubble(Msg m) {
    final me = m.role == 'user';
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
        decoration: BoxDecoration(
          color: me ? Colors.blue.shade700 : Colors.grey.shade800,
          borderRadius: BorderRadius.circular(14),
        ),
        child: me
            ? SelectableText(m.content, style: const TextStyle(fontSize: 15))
            : (m.content.isEmpty
                ? const Text('...')
                : MarkdownBody(data: m.content, selectable: true)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ready || current == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final c = current!;
    final sorted = [...chats]..sort((a, b) => b.updated.compareTo(a.updated));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
            Text('${models[c.model] ?? c.model} · ${c.persona}',
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.memory),
            tooltip: 'Model',
            onSelected: (v) async {
              setState(() => c.model = v);
              await _save();
            },
            itemBuilder: (_) => models.entries
                .map((e) => CheckedPopupMenuItem<String>(
                      value: e.key,
                      checked: c.model == e.key,
                      child: Text(e.value),
                    ))
                .toList(),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.face),
            tooltip: 'Personality',
            onSelected: (v) async {
              if (v == 'Custom') {
                final ok = await _editCustom();
                if (!ok) return;
              }
              setState(() => c.persona = v);
              await _save();
            },
            itemBuilder: (_) => [...personas.keys, 'Custom']
                .map((k) => CheckedPopupMenuItem<String>(
                      value: k,
                      checked: c.persona == k,
                      child: Text(k),
                    ))
                .toList(),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('New chat'),
              onTap: () async {
                Navigator.pop(context);
                await _newChatTap();
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.system_update),
              title: const Text('Check for update'),
              onTap: () {
                Navigator.pop(context);
                Updater.check(context, manual: true);
              },
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                children: sorted
                    .map((x) => ListTile(
                          selected: x == current,
                          title: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(x.persona, style: const TextStyle(fontSize: 11)),
                          onTap: () {
                            setState(() => current = x);
                            Navigator.pop(context);
                            _scrollDown();
                          },
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) {
                              if (v == 'rename') _rename(x);
                              if (v == 'delete') _delete(x);
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'rename', child: Text('Rename')),
                              PopupMenuItem(value: 'delete', child: Text('Delete')),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          ]),
        ),
      ),
      body: Column(children: [
        Expanded(
          child: c.msgs.isEmpty
              ? const Center(
                  child: Text('Kichu jiggesh korun...', style: TextStyle(color: Colors.grey)),
                )
              : ListView.builder(
                  controller: sc,
                  padding: const EdgeInsets.all(12),
                  itemCount: c.msgs.length,
                  itemBuilder: (_, i) => _bubble(c.msgs[i]),
                ),
        ),
        if (busy) const LinearProgressIndicator(minHeight: 2),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: ctrl,
                  minLines: 1,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    hintText: 'Message likhun...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              IconButton(onPressed: busy ? null : send, icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}
