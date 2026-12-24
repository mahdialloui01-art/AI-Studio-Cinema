import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const _editorApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

class ScreenplayEditorPage extends StatefulWidget {
  final String projectId;
  const ScreenplayEditorPage({super.key, required this.projectId});

  @override
  State<ScreenplayEditorPage> createState() => _ScreenplayEditorPageState();
}

class _ScreenplayEditorPageState extends State<ScreenplayEditorPage> {
  final _title = TextEditingController();
  final _logline = TextEditingController();
  final _synopsis = TextEditingController();
  Map<String, dynamic> _planData = {};\n  List<Map<String, dynamic>> _characters = [];
  List<Map<String, dynamic>> _scenes = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _logline.dispose();
    _synopsis.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final response = await http.get(Uri.parse('$_editorApiBaseUrl/api/projects/${widget.projectId}'));
      if (response.statusCode != 200) throw Exception('تعذر تحميل المشروع');
      final project = jsonDecode(response.body) as Map<String, dynamic>;
      final plan = project['plan'];
      if (plan is! Map) throw Exception('أنشئ مخطط القصة أولاً ثم افتح المحرر');
      _title.text = plan['title']?.toString() ?? '';
      _logline.text = plan['logline']?.toString() ?? '';
      _synopsis.text = plan['synopsis']?.toString() ?? '';
      _characters = (plan['characters'] as List? ?? [])
          .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      _scenes = (plan['scenes'] as List? ?? [])
          .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editFields({
    required String heading,
    required Map<String, dynamic> target,
    required List<(String, String)> fields,
  }) async {
    final controllers = <String, TextEditingController>{
      for (final field in fields)
        field.$1: TextEditingController(text: target[field.$1]?.toString() ?? ''),
    };
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(heading),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final field in fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: controllers[field.$1],
                      keyboardType: field.$1 == 'duration_seconds' ? TextInputType.number : TextInputType.multiline,
                      minLines: field.$1 == 'summary' || field.$1 == 'description' || field.$1 == 'visual_direction' || field.$1 == 'audio_direction' || field.$1 == 'motivation' ? 2 : 1,
                      maxLines: 5,
                      decoration: InputDecoration(labelText: field.$2, border: const OutlineInputBorder()),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حفظ التعديل')),
        ],
      ),
    );
    if (accepted == true && mounted) {
      for (final field in fields) {
        final value = controllers[field.$1]!.text.trim();
        target[field.$1] = field.$1 == 'duration_seconds'
            ? (int.tryParse(value) ?? target['duration_seconds'] ?? 60)
            : value;
      }
      setState(() {});
    }
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }

  Future<void> _save() async {
    setState(() { _saving = true; _error = null; });
    try {
      final response = await http.patch(
        Uri.parse('$_editorApiBaseUrl/api/projects/${widget.projectId}/plan'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'plan': {
          ..._planData,
          'title': _title.text.trim(),
          'logline': _logline.text.trim(),
          'synopsis': _synopsis.text.trim(),
          'characters': _characters,
          'scenes': _scenes,
        }}),
      );
      if (response.statusCode != 200) {
        dynamic body;
        try { body = jsonDecode(response.body); } catch (_) {}
        final detail = body is Map ? body['detail'] : null;
        throw Exception(detail?.toString() ?? 'فشل حفظ السيناريو (${response.statusCode})');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ تعديلات السيناريو')));
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('محرر السيناريو'),
        actions: [
          IconButton(
            tooltip: 'حفظ',
            onPressed: _loading || _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_error!, style: const TextStyle(color: Colors.orangeAccent)),
                  ),
                TextField(controller: _title, decoration: const InputDecoration(labelText: 'عنوان العمل', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: _logline, minLines: 2, maxLines: 3, decoration: const InputDecoration(labelText: 'الفكرة الدرامية المختصرة', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: _synopsis, minLines: 4, maxLines: 8, decoration: const InputDecoration(labelText: 'ملخص القصة', border: OutlineInputBorder())),
                const SizedBox(height: 24),
                Text('الشخصيات (${_characters.length})', style: Theme.of(context).textTheme.titleLarge),
                for (var i = 0; i < _characters.length; i++)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                      title: Text(_characters[i]['name']?.toString() ?? 'شخصية'),
                      subtitle: Text(_characters[i]['role']?.toString() ?? ''),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _editFields(
                        heading: 'تعديل الشخصية',
                        target: _characters[i],
                        fields: [('name', 'الاسم'), ('role', 'الدور'), ('description', 'الوصف'), ('motivation', 'الدافع')],
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                Text('المشاهد (${_scenes.length})', style: Theme.of(context).textTheme.titleLarge),
                for (var i = 0; i < _scenes.length; i++)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text(_scenes[i]['title']?.toString() ?? 'مشهد'),
                      subtitle: Text('المدة: ${_scenes[i]['duration_seconds'] ?? 60} ثانية'),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _editFields(
                        heading: 'تعديل المشهد ${i + 1}',
                        target: _scenes[i],
                        fields: [
                          ('title', 'عنوان المشهد'),
                          ('duration_seconds', 'المدة بالثواني'),
                          ('summary', 'ملخص المشهد'),
                          ('purpose', 'هدف المشهد'),
                          ('visual_direction', 'التوجيه البصري'),
                          ('audio_direction', 'التوجيه الصوتي'),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save),
                  label: const Text('حفظ جميع التعديلات'),
                ),
                const SizedBox(height: 12),
                const Text('يمكن تعديل السيناريو في مرحلتي التخطيط والكتابة فقط. بعد بدء الإنتاج يصبح المخطط مقفلاً لحماية سير العمل.', style: TextStyle(color: Colors.white60, height: 1.5)),
              ],
            ),
    );
  }
}
