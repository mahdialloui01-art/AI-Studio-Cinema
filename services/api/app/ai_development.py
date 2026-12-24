import json
import re
import httpx
from fastapi import HTTPException
from .ai_engine import AI_BASE_URL, AI_MODEL, AI_TIMEOUT_SECONDS, SYSTEM_PROMPT

async def develop_project(project, instruction: str = "") -> dict:
    if not AI_BASE_URL:
        raise HTTPException(status_code=503, detail={
            "code": "AI_ENGINE_NOT_CONFIGURED",
            "message": "شغّل خادم نموذج مفتوح واضبط AI_BASE_URL أولاً."
        })
    brief = {
        "kind": project.kind.value, "title": project.title, "idea": project.idea,
        "language": project.language, "target_minutes": project.target_minutes,
        "additional_direction": instruction
    }
    system = SYSTEM_PROMPT + """
أنت كاتب سيناريو ومخطط إنتاج. أعد JSON صالحاً فقط دون Markdown.
المفاتيح: title, logline, synopsis, characters, scenes.
كل شخصية: name, role, description, motivation.
كل مشهد: title, duration_seconds, summary, visual_direction, audio_direction.
اكتب معالجة مترابطة، ولا تدّع أن الوسائط أُنتجت."""
    try:
        async with httpx.AsyncClient(timeout=AI_TIMEOUT_SECONDS) as client:
            response = await client.post(
                f"{AI_BASE_URL}/chat/completions",
                json={"model": AI_MODEL, "messages": [
                    {"role": "system", "content": system},
                    {"role": "user", "content": json.dumps(brief, ensure_ascii=False)}
                ], "temperature": 0.75}
            )
            response.raise_for_status()
            raw = response.json()["choices"][0]["message"]["content"]
        raw = re.sub(r"^\s*```(?:json)?\s*|\s*```\s*$", "", raw.strip(), flags=re.I)
        plan = json.loads(raw)
        if not isinstance(plan, dict):
            raise ValueError("Expected JSON object")
        for key in ("title", "logline", "synopsis"):
            if not isinstance(plan.get(key), str) or not plan[key].strip():
                raise ValueError(f"Missing {key}")
        people, scenes = plan.get("characters"), plan.get("scenes")
        if not isinstance(people, list) or not 1 <= len(people) <= 20:
            raise ValueError("Invalid characters")
        if not isinstance(scenes, list) or not 1 <= len(scenes) <= 80:
            raise ValueError("Invalid scenes")
        for index, scene in enumerate(scenes, 1):
            if not isinstance(scene, dict) or not isinstance(scene.get("title"), str) or not isinstance(scene.get("summary"), str):
                raise ValueError("Invalid scene")
            scene["number"] = index
            scene.setdefault("duration_seconds", max(1, project.target_minutes * 60 // len(scenes)))
            scene.setdefault("visual_direction", "")
            scene.setdefault("audio_direction", "")
        plan.update({
            "version": "0.2.0", "method": "ai_generated_open_model",
            "is_finished_screenplay": False, "scene_count": len(scenes),
            "target_duration_seconds": project.target_minutes * 60,
            "notice": "مسودة مولدة بنموذج مفتوح؛ راجعها قبل الإنتاج."
        })
        return plan
    except httpx.TimeoutException:
        raise HTTPException(status_code=504, detail="انتهت مهلة انتظار نموذج الذكاء الاصطناعي.")
    except httpx.HTTPError:
        raise HTTPException(status_code=502, detail="تعذر الاتصال بخادم النموذج المفتوح.")
    except (KeyError, IndexError, ValueError, TypeError, json.JSONDecodeError):
        raise HTTPException(status_code=502, detail="أعاد النموذج مخططاً غير صالح؛ أعد المحاولة.")
