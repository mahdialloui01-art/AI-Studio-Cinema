import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const _apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

class AiDirectorPage extends StatefulWidget {
  const AiDirectorPage({super.key});

  @override
  State<AiDirectorPage> createState() => _AiDirectorPageState();
}

class _AiDirectorPageState extends State<AiDirectorPage> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<Map<String, String>> _messages = [
    {
      'role': 'assistant',
      'content': 'مرحباً! أنا AI Director. أخبرني بفكرة فيلمك أو مسلسلِك وسأساعدك في تطويرها. يلزم ربط نموذج مفتوح بالخادم حتى أتمكن من الرد.'
    }
  ];
  bool _sending = false;
  String? _status;

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _messages.add({'role': 'user', 'content': text});
      _controller.clear();
      _sending = true;
      _status = null;
    });
    try {
      final history = _messages
          .where((m) => m['role'] != 'assistant' || _messages.indexOf(m) != 0)
          .toList()
          .take(12)
          .map((m) => {'role': m['role'], 'content': m['content']})
          .toList();
      final response = await http.post(
        Uri.parse('$_apiBaseUrl/api/ai/chat'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message': text,
          'history': history.length > 1 ? history.sublist(0, history.length - 1) : [],
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        setState(() => _messages.add({
          'role': 'assistant',
          'content': data['reply']?.toString() ?? 'لم يصل رد صالح.'
        }));
      } else {
        final detail = data is Map ? data['detail'] : null;
        final message = detail is Map ? detail['message'] : detail;
        setState(() => _status = message?.toString() ?? 'تعذر الاتصال بالمحرك (${response.statusCode}).');
      }
    } catch (_) {
      setState(() => _status = 'تعذر الاتصال بالخادم. تحقق من عنوان API واتصال الإنترنت.');
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.animateTo(
              _scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AI Director')),
    body: Column(children: [
      Expanded(
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          itemCount: _messages.length + (_sending ? 1 : 0),
          itemBuilder: (context, index) {
            if (_sending && index == _messages.length) {
              return const Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                ),
              );
            }
            final item = _messages[index];
            final isUser = item['role'] == 'user';
            return Align(
              alignment: isUser ? Alignment.centerLeft : Alignment.centerRight,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 340),
                margin: const EdgeInsets.symmetric(vertical: 6),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isUser ? const Color(0xFF312E81) : const Color(0xFF172033),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(item['content'] ?? '', style: const TextStyle(height: 1.5)),
              ),
            );
          },
        ),
      ),
      if (_status != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Text(_status!, style: const TextStyle(color: Colors.orangeAccent)),
        ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: const InputDecoration(
                  hintText: 'اكتب فكرتك أو اسأل المخرج...',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send_rounded),
            ),
          ]),
        ),
      ),
    ]),
  );
}
