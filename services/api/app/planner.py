"""Deterministic screenplay planning scaffold.

This creates an editable production outline from project metadata. It is not an
LLM and does not claim to write a finished, original screenplay.
"""
from math import ceil
from .models import Project

BEATS = [
    ("الافتتاح", "عرّف العالم والشخصية الرئيسية والحياة قبل التغيير."),
    ("الحدث المحرّك", "قدّم الحدث الذي يقلب الوضع ويفرض هدفاً واضحاً."),
    ("القرار", "اجعل الشخصية تتخذ قراراً يطلق الرحلة."),
    ("العقبة الأولى", "قدّم عائقاً يكشف نقطة ضعف الشخصية."),
    ("تصاعد الصراع", "ارفع المخاطر وأضف معلومة تغيّر فهم الأحداث."),
    ("منتصف الحكاية", "قدّم تحولاً كبيراً يجعل العودة إلى الوضع السابق صعبة."),
    ("أزمة", "ضع الشخصية أمام خسارة أو اختيار صعب."),
    ("الذروة", "اجعل الشخصية تواجه الصراع الأساسي وتتحمل نتيجة قرارها."),
    ("الخاتمة", "أظهر أثر الأحداث وأغلق السؤال الدرامي الرئيسي."),
]

def build_plan(project: Project) -> dict:
    # Aim for roughly 90 seconds per scene, with at least one scene.
    scene_count = max(1, ceil(project.target_minutes * 60 / 90))
    scenes = []
    total_seconds = project.target_minutes * 60
    base_duration = total_seconds // scene_count
    remainder = total_seconds % scene_count

    for index in range(scene_count):
        beat_index = min(len(BEATS) - 1, index * len(BEATS) // scene_count)
        beat_name, beat_goal = BEATS[beat_index]
        duration = base_duration + (1 if index < remainder else 0)
        scenes.append({
            "number": index + 1,
            "title": f"{beat_name} — مشهد {index + 1}",
            "duration_seconds": duration,
            "purpose": beat_goal,
            "visual_direction": "يُحدّد الموقع، التكوين، حركة الكاميرا والإضاءة بعد اعتماد المعالجة.",
            "audio_direction": "يُحدّد الحوار والمؤثرات والموسيقى بعد كتابة المشهد.",
            "script_status": "outline_only",
        })

    kind_labels = {
        "film": "فيلم",
        "series": "مسلسل",
        "advertisement": "إعلان",
        "short_video": "فيديو قصير",
        "documentary": "وثائقي",
        "other": "عمل مرئي",
    }
    return {
        "version": "0.1.0",
        "method": "deterministic_outline_template",
        "is_finished_screenplay": False,
        "kind_label": kind_labels.get(project.kind.value, "عمل مرئي"),
        "title": project.title,
        "language": project.language,
        "idea": project.idea,
        "logline": f"{project.idea[:240]}",
        "synopsis": (
            "ملخص أولي يحتاج إلى تطوير إبداعي ومراجعة بشرية. "
            "هذه المسودة تنظّم الفكرة فقط ولا تمثل سيناريو نهائياً."
        ),
        "characters": [
            {
                "id": "protagonist",
                "role": "الشخصية الرئيسية",
                "name": "يُحدّد لاحقاً",
                "motivation": "تُستخرج وتُراجع أثناء تطوير السيناريو.",
            },
            {
                "id": "opposition",
                "role": "القوة المعارضة",
                "name": "يُحدّد لاحقاً",
                "motivation": "تُحدّد وفق طبيعة الصراع.",
            },
        ],
        "scene_count": scene_count,
        "target_duration_seconds": total_seconds,
        "scenes": scenes,
        "next_step": "تطوير الشخصيات وكتابة حوار ومشاهد كاملة بموافقة المستخدم.",
        "notice": "مخطط أولي آلي بالقواعد؛ لا يوجد نموذج توليد نصوص موصول حالياً.",
    }
