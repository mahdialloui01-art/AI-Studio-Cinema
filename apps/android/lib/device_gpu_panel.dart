import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DeviceGpuPanel extends StatefulWidget {
  const DeviceGpuPanel({super.key});

  @override
  State<DeviceGpuPanel> createState() => _DeviceGpuPanelState();
}

class _DeviceGpuPanelState extends State<DeviceGpuPanel> {
  static const _channel = MethodChannel('ai_studio_cinema/device');
  late Future<Map<String, dynamic>> _deviceInfo;

  @override
  void initState() {
    super.initState();
    _deviceInfo = _readDeviceInfo();
  }

  Future<Map<String, dynamic>> _readDeviceInfo() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getDeviceInfo');
      return result ?? <String, dynamic>{'available': false, 'error': 'لم تصل معلومات الجهاز'};
    } on PlatformException catch (error) {
      return <String, dynamic>{'available': false, 'error': error.message ?? error.code};
    } catch (error) {
      return <String, dynamic>{'available': false, 'error': error.toString()};
    }
  }

  String _memory(dynamic value) {
    final mb = (value as num?)?.toDouble();
    if (mb == null || mb <= 0) return 'غير متاح';
    return mb >= 1024 ? '${(mb / 1024).toStringAsFixed(1)} GB' : '${mb.round()} MB';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _deviceInfo,
      builder: (context, snapshot) {
        final info = snapshot.data;
        final available = info?['available'] == true;
        final renderer = info?['gpuRenderer']?.toString() ?? 'جارٍ الفحص...';
        final isSoftware = info?['softwareRenderer'] == true;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: const [
                Icon(Icons.memory_rounded, color: Color(0xFFC4B5FD)),
                SizedBox(width: 9),
                Text('قدرات جهازك المحلي', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 12),
              if (snapshot.connectionState == ConnectionState.waiting)
                const LinearProgressIndicator()
              else if (!available)
                Text(info?['error']?.toString() ?? 'تعذر قراءة معلومات الجهاز',
                    style: const TextStyle(color: Colors.orangeAccent))
              else ...[
                _infoRow('الجهاز', info?['model']?.toString() ?? 'غير معروف'),
                _infoRow('معالج الرسوميات', renderer),
                _infoRow('OpenGL ES', info?['openGlVersion']?.toString() ?? 'غير متاح'),
                _infoRow('ذاكرة RAM الكلية', _memory(info?['totalRamMb'])),
                _infoRow('ذاكرة التطبيق', _memory(info?['appMemoryMb'])),
                const SizedBox(height: 8),
                Row(children: [
                  Icon(isSoftware ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                      size: 17, color: isSoftware ? Colors.orangeAccent : const Color(0xFF86EFAC)),
                  const SizedBox(width: 7),
                  Expanded(child: Text(
                    isSoftware ? 'تم اكتشاف عرض رسومي برمجي، وليس GPU فعلياً.'
                        : 'تم التعرف على مسرّع الرسوميات في الهاتف.',
                    style: TextStyle(fontSize: 12, color: isSoftware ? Colors.orangeAccent : const Color(0xFFBBF7D0)),
                  )),
                ]),
              ],
              const SizedBox(height: 10),
              const Text(
                'هذه قراءة لقدرات الرسوميات فقط. تشغيل نماذج AI محلياً يحتاج محرك استدلال ونموذجاً متوافقين؛ لم يتم تفعيل توليد الفيديو المحلي بعد.',
                style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.5),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () => setState(() => _deviceInfo = _readDeviceInfo()),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('إعادة الفحص'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _infoRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 112, child: Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12))),
      Expanded(child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
    ]),
  );
}
