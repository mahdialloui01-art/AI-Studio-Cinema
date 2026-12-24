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
  final List<Map<String, String>> _messages = [];
  bool _sending = false;
  bool _checking = true;
  bool _engineAvailable = false;
  String _engineMessage = 'نفحص اتصال محرك الذكاء الاصطناعي...';
  String? _status;

  @override
  void initState() {
    super.initState();
    _messages.add({
      'role': 'assistant',
      'content': 'مرحباً! أنا AI Director، مساعدك في تطوير الأفلام والمسلسلات والإعلانات. اكتب فكرتك لنبدأ.'
    });
    _checkEngine();
  }

  Future<void> _checkEngine() async {
    try {
      final response = await http.get(Uri.parse('$_apiBaseUrl/api/ai/status'));
      final data = jsonDecode(response.body);
      if (!mounted) return;
      setState(() {
        _engineAvailable = response.statusCode == 200 && data['available'] == true;
        _engineMessage = _engineAvailable
            ? 'المحرك متصل: ${data['model'] ?? 'نموذج مفتوح'}'
            : 'واجهة AI جاهزة، لكن نموذج الذكاء الاصطناعي لم يُربط بالخادم بعد.';
        _checking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _engineAvailable = false;
        _engineMessage = 'تعذر الوصول إلى API. تحقق من عنوان الخادم.';
        _checking = false;
      });
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    final history = _messages
        .where((m) => m['role'] == 'user' || m['role'] == 'assistant')
        .toList()
        .take(12)
        .map((m) => {'role': m['role'], 'content': m['content']})
        .toList();
    setState(() {
      _messages.add({'role': 'user', 'content': text});
      _controller.clear();
      _sending = true;
      _status = null;
    });
    try {
      final response = await http.post(
        Uri.parse('$_apiBaseUrl/api/ai/chat'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'message': text, 'history': history}),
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
    appBar: AppBar(
      title: const Text('AI Director'),
      actions: [
        IconButton(onPressed: _checking ? null : _checkEngine, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: _engineAvailable ? const Color(0xFF123B32) : const Color(0xFF3B2B16),
        child: Row(children: [
          Icon(_engineAvailable ? Icons.check_circle : Icons.info_outline,
            color: _engineAvailable ? Colors.greenAccent : Colors.orangeAccent, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(_engineMessage, style: const TextStyle(fontSize: 12))),
        ]),
      ),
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
