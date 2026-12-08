import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// TODO: apnar Supabase Project URL ar anon key boshan
const url = 'https://ydhsxmhbfhuujkeqwuel.supabase.co/functions/v1/chat';
const anonKey = 'sb_publishable_WyQLAIpx1JQR5aagkJJr5g_qTDMJllP';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'My Chat',
        theme: ThemeData.dark(useMaterial3: true),
        home: const ChatPage(),
      );
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final List<Map<String, String>> msgs = [];
  final ctrl = TextEditingController();
  bool loading = false;

  Future<void> send() async {
    final text = ctrl.text.trim();
    if (text.isEmpty || loading) return;
    ctrl.clear();
    setState(() {
      msgs.add({'role': 'user', 'content': text});
      loading = true;
    });
    try {
      final r = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $anonKey',
        },
        body: jsonEncode({'messages': msgs}),
      );
      final reply = jsonDecode(utf8.decode(r.bodyBytes))['reply'] ?? 'Error';
      setState(() => msgs.add({'role': 'assistant', 'content': reply}));
    } catch (e) {
      setState(() => msgs.add({'role': 'assistant', 'content': 'Error: $e'}));
    }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My AI Chat'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: 'New chat',
            onPressed: () => setState(() => msgs.clear()),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: msgs.length,
            itemBuilder: (_, i) {
              final m = msgs[i];
              final me = m['role'] == 'user';
              return Align(
                alignment: me ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.8),
                  decoration: BoxDecoration(
                    color: me ? Colors.blue.shade700 : Colors.grey.shade800,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SelectableText(m['content']!),
                ),
              );
            },
          ),
        ),
        if (loading) const LinearProgressIndicator(),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: ctrl,
                  onSubmitted: (_) => send(),
                  decoration: const InputDecoration(
                    hintText: 'Message likhun...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              IconButton(onPressed: send, icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}
