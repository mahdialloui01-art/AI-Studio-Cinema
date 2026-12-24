import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import 'screenplay_editor_page.dart';

const _projectApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

class ProjectDetailPage extends StatefulWidget {
  final String projectId;
  const ProjectDetailPage({super.key, required this.projectId});

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  Map<String, dynamic>? _project;
  bool _loading = true;
  bool _working = false;
  String? _error;
  final _instruction = TextEditingController();
  bool _renderingVideo = false;
  VideoPlayerController? _videoController;
  String? _videoMessage;

  Future<void> _renderVideo() async {
    if (_renderingVideo) return;
    setState(() { _renderingVideo = true; _error = null; _videoMessage = 'جارٍ إنشاء فيديو المعاينة...'; });
    try {
      final response = await http.post(Uri.parse('$_projectApiBaseUrl/api/projects/${widget.projectId}/render-video'));
      final data = jsonDecode(response.body);
      if (response.statusCode != 200) {
        final detail = data is Map ? data['detail'] : null;
        throw Exception(detail?.toString() ?? 'فشل توليد الفيديو (${response.statusCode})');
      }
      final relative = data['video_url']?.toString();
      if (relative == null || relative.isEmpty) throw Exception('الخادم لم يُرجع رابط الفيديو.');
      final uri = Uri.parse(_projectApiBaseUrl).resolve(relative);
      final next = VideoPlayerController.networkUrl(uri);
      await next.initialize();
      await _videoController?.dispose();
      if (!mounted) { await next.dispose(); return; }
      setState(() { _videoController = next; _videoMessage = data['message']?.toString(); });
      await next.setLooping(true);
      await next.play();
    } catch (e) {
      if (mounted) setState(() { _error = e.toString().replaceFirst('Exception: ', ''); _videoMessage = null; });
    } finally {
      if (mounted) setState(() => _renderingVideo = false);
    }
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final response = await http.get(Uri.parse('$_projectApiBaseUrl/api/projects/${widget.projectId}'));
      if (response.statusCode != 200) throw Exception('تعذر تحميل المشروع (${response.statusCode})');
      if (mounted) setState(() => _project = jsonDecode(response.body) as Map<String, dynamic>);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _develop({required bool withAi}) async {
    setState(() { _working = true; _error = null; });
    try {
      final uri = Uri.parse('$_projectApiBaseUrl/api/projects/${widget.projectId}/${withAi ? 'ai-develop' : 'plan'}');
      final response = await (withAi
          ? http.post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode({'instruction': _instruction.text.trim()}))
          : http.post(uri));
      if (response.statusCode != 200) {
        dynamic data;
        try { data = jsonDecode(response.body); } catch (_) {}
        final detail = data is Map ? data['detail'] : null;
        final message = detail is Map ? detail['message'] : detail;
        throw Exception(message?.toString() ?? 'فشل تطوير المخطط (${response.statusCode})');
      }
      if (mounted) setState(() => _project = jsonDecode(response.body) as Map<String, dynamic>);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _instruction.dispose(); _videoController?.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final plan = _project?['plan'] is Map ? _project!['plan'] as Map : null;
    final scenes = plan?['scenes'] is List ? plan!['scenes'] as List : const [];
    final people = plan?['characters'] is List ? plan!['characters'] as List : const [];
    return Scaffold(
      appBar: AppBar(title: Text(_project?['title']?.toString() ?? 'تفاصيل المشروع'), actions: [
        IconButton(onPressed: _loading || _working ? null : _load, icon: const Icon(Icons.refresh)),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _project == null
              ? Center(child: Text(_error ?? 'تعذر تحميل المشروع'))
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF171C35),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_project!['title']?.toString() ?? 'مشروع', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(_project!['idea']?.toString() ?? '', style: const TextStyle(height: 1.6, color: Colors.white70)),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        Chip(label: Text('المرحلة: ${_project!['stage'] ?? 'planning'}')),
                        Chip(label: Text('التقدم: ${_project!['progress'] ?? 0}%')),
                        Chip(label: Text('الحالة: ${_project!['status'] ?? 'queued'}')),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _working || plan == null ? null : () async {
                      await Navigator.push(context, MaterialPageRoute(
                        builder: (_) => ScreenplayEditorPage(projectId: widget.projectId),
                      ));
                      if (mounted) _load();
                    },
                    icon: const Icon(Icons.edit_note),
                    label: const Text('فتح محرر السيناريو'),
                  ),
                  const SizedBox(height: 18),
                  const Text('تطوير القصة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _instruction,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'توجيه إضافي للمخرج (اختياري)',
                      hintText: 'مثلاً: اجعل النهاية مفاجئة وركز على تطور البطل',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _working ? null : () => _develop(withAi: true),
                    icon: _working ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_awesome),
                    label: const Text('طوّر بالذكاء الاصطناعي'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _working ? null : () => _develop(withAi: false),
                    icon: const Icon(Icons.account_tree_outlined),
                    label: const Text('إنشاء مخطط أولي دون نموذج AI'),
                  ),
                  if (_error != null) Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_error!, style: const TextStyle(color: Colors.orangeAccent)),
                  ),

                  const SizedBox(height: 20),
                  const Text('إنتاج الفيديو', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('أنشئ الآن فيديو معاينة متحركاً من ترتيب المشاهد والنصوص. لا يحتاج إلى API مدفوع أو GPU سحابي.',
                    style: TextStyle(color: Colors.white70, height: 1.5)),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _renderingVideo || scenes.isEmpty ? null : _renderVideo,
                    icon: _renderingVideo
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.movie_creation_outlined),
                    label: Text(_renderingVideo ? 'جارٍ إنشاء الفيديو...' : 'ولّد فيديو المعاينة MP4'),
                  ),
                  if (_videoMessage != null) Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_videoMessage!, style: const TextStyle(color: Colors.lightBlueAccent, fontSize: 12)),
                  ),
                  if (_videoController?.value.isInitialized == true) ...[
                    const SizedBox(height: 12),
                    AspectRatio(
                      aspectRatio: _videoController!.value.aspectRatio,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: VideoPlayer(_videoController!),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _videoController!.value.isPlaying
                          ? _videoController!.pause()
                          : _videoController!.play(),
                      icon: Icon(_videoController!.value.isPlaying ? Icons.pause : Icons.play_arrow),
                      label: const Text('تشغيل / إيقاف'),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text('المعالجة: ${plan?['title'] ?? 'لم يُنشأ مخطط بعد'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  if (plan != null) ...[
                    const SizedBox(height: 8),
                    Text(plan['logline']?.toString() ?? '', style: const TextStyle(color: Colors.white70, height: 1.5)),
                    const SizedBox(height: 8),
                    Text(plan['synopsis']?.toString() ?? '', style: const TextStyle(height: 1.5)),
                    const SizedBox(height: 18),
                    Text('الشخصيات (${people.length})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    ...people.map((p) => Card(
                      color: const Color(0xFF151C2D),
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                        title: Text(p is Map ? (p['name']?.toString() ?? 'شخصية') : 'شخصية'),
                        subtitle: Text(p is Map ? '${p['role'] ?? ''}\n${p['description'] ?? p['motivation'] ?? ''}' : p.toString()),
                        isThreeLine: true,
                      ),
                    )),
                    const SizedBox(height: 12),
                    Text('المشاهد (${scenes.length})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    ...scenes.map((s) {
                      final scene = s is Map ? s : <String, dynamic>{};
                      return Card(
                        color: const Color(0xFF151C2D),
                        child: ExpansionTile(
                          leading: CircleAvatar(child: Text('${scene['number'] ?? ''}')),
                          title: Text(scene['title']?.toString() ?? 'مشهد'),
                          subtitle: Text('المدة: ${scene['duration_seconds'] ?? 0} ثانية'),
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          children: [
                            _detailLine('ملخص المشهد', scene['summary'] ?? scene['purpose']),
                            _detailLine('التوجيه البصري', scene['visual_direction']),
                            _detailLine('التوجيه الصوتي', scene['audio_direction']),
                          ],
                        ),
                      );
                    }),
                    if (plan['notice'] != null) Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(plan['notice'].toString(), style: const TextStyle(color: Colors.white38, fontSize: 12)),
                    ),
                  ] else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 22),
                      child: Text('أنشئ مخططاً أولياً أو اربط نموذجاً مفتوحاً لتوليد معالجة القصة والشخصيات والمشاهد.'),
                    ),
                ]),
    );
  }

  Widget _detailLine(String label, dynamic value) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Align(
      alignment: Alignment.centerRight,
      child: Text('$label: ${value?.toString() ?? '—'}', style: const TextStyle(height: 1.5, color: Colors.white70)),
    ),
  );
}
