"""OpenAI-compatible AI adapter for Groq and self-hosted open models.

Groq configuration:
  AI_BASE_URL=https://api.groq.com/openai/v1
  AI_API_KEY=<stored as a secret in the hosting provider>
  AI_MODEL=openai/gpt-oss-20b

Local Ollama can still be used without AI_API_KEY.
"""
import os

import httpx
from fastapi import HTTPException
from pydantic import BaseModel, Field

AI_BASE_URL = os.getenv("AI_BASE_URL", "").strip().rstrip("/")
AI_API_KEY = os.getenv("AI_API_KEY", "").strip()
AI_MODEL = os.getenv("AI_MODEL", "qwen2.5:3b").strip()
AI_TIMEOUT_SECONDS = float(os.getenv("AI_TIMEOUT_SECONDS", "90"))
IS_GROQ = "api.groq.com" in AI_BASE_URL.lower()
AI_CONFIGURED = bool(AI_BASE_URL) and (not IS_GROQ or bool(AI_API_KEY))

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
    engine: str = "openai_compatible_api"

def ai_status():
    if IS_GROQ:
        engine = "groq"
    elif AI_BASE_URL:
        engine = "openai_compatible_self_hosted"
    else:
        engine = "not_configured"
    return {
        "available": AI_CONFIGURED,
        "configured": AI_CONFIGURED,
        "engine": engine,
        "model": AI_MODEL,
        "free_only": True,
        "requires_configuration": not AI_CONFIGURED,
        "api_key_configured": bool(AI_API_KEY) if IS_GROQ else None,
        "note": (
            "الإعدادات موجودة؛ لم يتم اختبار اتصال النموذج بعد."
            if AI_CONFIGURED
            else "يلزم ضبط AI_BASE_URL، وإضافة AI_API_KEY عند استخدام Groq."
        ),
    }

async def chat(request: ChatRequest) -> ChatResponse:
    if not AI_CONFIGURED:
        raise HTTPException(
            status_code=503,
            detail={
                "code": "AI_ENGINE_NOT_CONFIGURED",
                "message": "محرك الذكاء الاصطناعي غير مهيأ. تحقق من AI_BASE_URL ومفتاح AI_API_KEY عند استخدام Groq.",
            },
        )

    messages = [{"role": "system", "content": SYSTEM_PROMPT}]
    messages.extend(
        {"role": item.role, "content": item.content}
        for item in request.history[-12:]
    )
    messages.append({"role": "user", "content": request.message})

    headers = {"Authorization": f"Bearer {AI_API_KEY}"} if AI_API_KEY else {}
    try:
        async with httpx.AsyncClient(timeout=AI_TIMEOUT_SECONDS) as client:
            response = await client.post(
                f"{AI_BASE_URL}/chat/completions",
                headers=headers,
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
            return ChatResponse(
                reply=reply.strip(),
                model=AI_MODEL,
                engine="groq" if IS_GROQ else "openai_compatible_self_hosted",
            )
    except httpx.TimeoutException:
        raise HTTPException(
            status_code=504,
            detail="انتهت مهلة انتظار نموذج الذكاء الاصطناعي.",
        )
    except httpx.HTTPStatusError as exc:
        if exc.response.status_code == 429:
            raise HTTPException(
                status_code=429,
                detail="تم بلوغ حد الاستخدام أو معدل الطلبات لدى مزود النموذج. انتظر ثم أعد المحاولة.",
            )
        if exc.response.status_code == 401:
            raise HTTPException(
                status_code=502,
                detail="رفض مزود النموذج مفتاح API. تحقق من AI_API_KEY في إعدادات الخادم.",
            )
        raise HTTPException(
            status_code=502,
            detail="رفض مزود النموذج الطلب أو تعذر إكماله. تحقق من عنوان الخدمة واسم النموذج.",
        )
    except (httpx.HTTPError, KeyError, IndexError, ValueError):
        raise HTTPException(
            status_code=502,
            detail="تعذر الحصول على رد صالح من خادم النموذج المفتوح.",
        )
