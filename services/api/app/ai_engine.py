"""Free-only adapter for an OpenAI-compatible local/open-model server.

Configure AI_BASE_URL to a self-hosted Ollama OpenAI-compatible endpoint,
for example http://127.0.0.1:11434/v1. No paid provider or API key is used.
"""
import os
import httpx
from fastapi import HTTPException
from pydantic import BaseModel, Field

AI_BASE_URL = os.getenv("AI_BASE_URL", "").strip().rstrip("/")
AI_MODEL = os.getenv("AI_MODEL", "qwen2.5:3b").strip()
AI_TIMEOUT_SECONDS = float(os.getenv("AI_TIMEOUT_SECONDS", "90"))

SYSTEM_PROMPT = """أنت AI Director، المخرج والمساعد الإبداعي داخل AI Studio Cinema.
تحدث مع المستخدم بالعربية الواضحة، وافهم اللهجة الجزائرية عند استخدامها.
ساعد في تطوير الأفلام والمسلسلات والإعلانات والوثائقيات والفيديوهات.
قدّم اقتراحات عملية للسيناريو والشخصيات والحوار وبناء المشاهد والإخراج والتصوير والصوت والمونتاج.
اسأل سؤالاً واحداً فقط عندما تكون هناك معلومة أساسية ناقصة.
لا تدّع أنك أنشأت صورة أو فيديو أو ملفاً ما لم تكن أداة فعلية قد أنشأته.
لا تدّع أن النشر تم؛ النشر يحتاج موافقة صريحة منفصلة.
سياسة التطبيق: مجاني فقط، لا اشتراكات ولا فوترة تلقائية ولا خدمات مدفوعة.
ميّز بوضوح بين الاقتراح الإبداعي وبين المهام التي نُفذت فعلياً داخل النظام."""

class ChatMessage(BaseModel):
    role: str = Field(pattern="^(user|assistant)$")
    content: str = Field(min_length=1, max_length=6000)

class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=6000)
    history: list[ChatMessage] = Field(default_factory=list, max_length=12)

class ChatResponse(BaseModel):
    reply: str
    model: str
    engine: str = "self_hosted_open_model"

def ai_status():
    return {
        "available": bool(AI_BASE_URL),
        "engine": "self_hosted_open_model",
        "model": AI_MODEL,
        "free_only": True,
        "requires_configuration": not bool(AI_BASE_URL),
        "note": "لا يوجد نموذج مضمّن أو مستضاف تلقائياً؛ يلزم تشغيل خادم نموذج مفتوح وضبط AI_BASE_URL."
    }

async def chat(request: ChatRequest) -> ChatResponse:
    if not AI_BASE_URL:
        raise HTTPException(
            status_code=503,
            detail={
                "code": "AI_ENGINE_NOT_CONFIGURED",
                "message": "محرك الذكاء الاصطناعي غير موصول بعد. شغّل نموذجاً مفتوح المصدر على خادم تملكه واضبط AI_BASE_URL."
            },
        )

    messages = [{"role": "system", "content": SYSTEM_PROMPT}]
    messages.extend(
        {"role": item.role, "content": item.content}
        for item in request.history[-12:]
    )
    messages.append({"role": "user", "content": request.message})

    try:
        async with httpx.AsyncClient(timeout=AI_TIMEOUT_SECONDS) as client:
            response = await client.post(
                f"{AI_BASE_URL}/chat/completions",
                json={
                    "model": AI_MODEL,
                    "messages": messages,
                    "temperature": 0.7,
                },
            )
            response.raise_for_status()
            payload = response.json()
            reply = payload["choices"][0]["message"]["content"]
            if not isinstance(reply, str) or not reply.strip():
                raise ValueError("Empty model response")
            return ChatResponse(reply=reply.strip(), model=AI_MODEL)
    except httpx.TimeoutException:
        raise HTTPException(status_code=504, detail="انتهت مهلة انتظار نموذج الذكاء الاصطناعي.")
    except (httpx.HTTPError, KeyError, IndexError, ValueError):
        raise HTTPException(status_code=502, detail="تعذر الحصول على رد صالح من خادم النموذج المفتوح.")
