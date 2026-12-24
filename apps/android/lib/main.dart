import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'ai_director_page.dart';
import 'project_detail_page.dart';
import 'device_gpu_panel.dart';

const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000');

void main() => runApp(const AiStudioCinemaApp());

class AiStudioCinemaApp extends StatelessWidget {
  const AiStudioCinemaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'AI Studio Cinema',
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF090D18),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8B5CF6), brightness: Brightness.dark),
      useMaterial3: true,
    ),
    home: const Directionality(textDirection: TextDirection.rtl, child: CinemaHomePage()),
  );
}

class CinemaHomePage extends StatefulWidget {
  const CinemaHomePage({super.key});
  @override
  State<CinemaHomePage> createState() => _CinemaHomePageState();
}

class _CinemaHomePageState extends State<CinemaHomePage> {
  final _idea = TextEditingController();
  final _title = TextEditingController();
  String _kind = 'film';
  bool _busy = false;
  String _message = 'اكتب فكرتك ودع الاستوديو يرتب مراحل الإنتاج.';
  List<dynamic> _projects = [];

  Future<void> _loadProjects() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/api/projects'));
      if (response.statusCode == 200 && mounted) {
        setState(() => _projects = jsonDecode(response.body) as List<dynamic>);
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر الاتصال بالخادم. تحقق من تشغيل API.');
    }
  }

  Future<void> _createProject() async {
    if (_idea.text.trim().length < 5) {
      setState(() => _message = 'اكتب فكرة أطول قليلاً حتى نبدأ.');
      return;
    }
    setState(() { _busy = true; _message = 'جارٍ إنشاء المشروع...'; });
    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/api/projects'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'idea': _idea.text.trim(),
          'title': _title.text.trim().isEmpty ? 'مشروع جديد' : _title.text.trim(),
          'kind': _kind, 'language': 'ar', 'target_minutes': 3,
        }),
      );
      if (response.statusCode == 201) {
        _idea.clear();
        _title.clear();
        await _loadProjects();
        if (mounted) setState(() => _message = 'تم إنشاء المشروع. محرك الإنتاج الحقيقي قيد الربط.');
      } else {
        if (mounted) setState(() => _message = 'لم ينجح إنشاء المشروع (${response.statusCode}).');
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'الخادم غير متاح حالياً. شغّل API أولاً.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void initState() { super.initState(); _loadProjects(); }
  @override
  void dispose() { _idea.dispose(); _title.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('AI Studio Cinema', style: TextStyle(fontWeight: FontWeight.w800)),
      actions: [
        IconButton(
          tooltip: 'AI Director',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiDirectorPage())),
          icon: const Icon(Icons.psychology_alt_rounded, color: Color(0xFFC4B5FD)),
        ),
        IconButton(onPressed: _loadProjects, icon: const Icon(Icons.refresh_rounded)),
        const SizedBox(width: 8),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(colors: [Color(0xFF312E81), Color(0xFF111827)], begin: Alignment.topRight, end: Alignment.bottomLeft),
            border: Border.all(color: Colors.white.withOpacity(.09)),
          ),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.movie_creation_outlined, size: 34, color: Color(0xFFC4B5FD)),
            SizedBox(height: 18),
            Text('من فكرتك إلى عالم سينمائي', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('اكتب الفكرة. نظّم القصة والشخصيات والمشاهد، ثم راجع العمل قبل النشر.', style: TextStyle(color: Color(0xFFD1D5DB), height: 1.6)),
            SizedBox(height: 14),
            Row(children: [Icon(Icons.verified_user_outlined, color: Color(0xFF86EFAC), size: 18), SizedBox(width: 7), Text('نسخة مجانية فقط — لا دفع تلقائي', style: TextStyle(color: Color(0xFFBBF7D0), fontWeight: FontWeight.w600))]),
          ]),
        ),
        const SizedBox(height: 18),
        const DeviceGpuPanel(),
        const SizedBox(height: 22),
        const Text('ابدأ مشروعاً جديداً', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'عنوان المشروع', prefixIcon: Icon(Icons.title), border: OutlineInputBorder())),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _kind,
          decoration: const InputDecoration(labelText: 'نوع الإنتاج', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'film', child: Text('فيلم')),
            DropdownMenuItem(value: 'series', child: Text('مسلسل')),
            DropdownMenuItem(value: 'advertisement', child: Text('إعلان')),
            DropdownMenuItem(value: 'short_video', child: Text('فيديو قصير')),
            DropdownMenuItem(value: 'documentary', child: Text('وثائقي')),
            DropdownMenuItem(value: 'other', child: Text('نوع آخر')),
          ],
          onChanged: (value) => setState(() => _kind = value ?? 'film'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _idea, minLines: 4, maxLines: 7,
          decoration: const InputDecoration(labelText: 'اكتب فكرة العمل', hintText: 'مثلاً: مسلسل خيال علمي تدور أحداثه في...', alignLabelWithHint: true, border: OutlineInputBorder()),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : _createProject,
          icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_awesome),
          label: Text(_busy ? 'جارٍ العمل...' : 'إنشاء المشروع'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
        const SizedBox(height: 10),
        Text(_message, style: const TextStyle(color: Color(0xFFA5B4FC))),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('مشاريعي', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          Text('${_projects.length} مشروع', style: const TextStyle(color: Colors.white54)),
        ]),
        const SizedBox(height: 10),
        if (_projects.isEmpty) const _EmptyProjects() else ..._projects.map((project) => Card(
          color: const Color(0xFF151C2D),
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.movie_outlined)),
            title: Text(project['title']?.toString() ?? 'مشروع'),
            subtitle: Text('المرحلة: ${project['stage'] ?? 'planning'}'),
            trailing: Text('${project['progress'] ?? 0}%'),
            onTap: () {
              final id = project['id']?.toString();
              if (id == null || id.isEmpty) return;
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ProjectDetailPage(projectId: id),
              ));
            },
          ),
        )),
        const SizedBox(height: 18),
        const Text('شفافية الإنتاج: إدارة المشاريع متاحة حالياً. توليد النصوص والصور والفيديو والصوت لم يُربط بعد. سنستخدم موارد ونماذج مجانية فقط؛ إذا لم تتوفر GPU مجانية، ينتظر الإنتاج أو يتوقف مؤقتاً دون أي رسوم.', style: TextStyle(color: Colors.white38, fontSize: 12, height: 1.5)),
      ],
    ),
  );
}

class _EmptyProjects extends StatelessWidget {
  const _EmptyProjects();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(color: const Color(0xFF111827), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white10)),
    child: const Column(children: [
      Icon(Icons.video_library_outlined, size: 34, color: Colors.white38),
      SizedBox(height: 8),
      Text('لا توجد مشاريع بعد', style: TextStyle(color: Colors.white70)),
    ]),
  );
}
