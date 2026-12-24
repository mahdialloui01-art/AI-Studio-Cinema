import os
import re
from pathlib import Path
from contextlib import asynccontextmanager
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, PlainTextResponse
from pydantic import BaseModel, Field
from .models import CreateProject, Project, Stage, UpdateProjectPlan
from .orchestrator import next_stage, stage_progress
from .planner import build_plan
from .policy import CAPABILITIES, FREE_ONLY
from .database import init_db, save_project, get_project as read_project, list_projects as read_projects
from .ai_engine import ChatRequest, chat as ai_chat, ai_status
from .ai_development import develop_project as ai_develop_project
from .video_renderer import render_storyboard_video

@asynccontextmanager
async def lifespan(app: FastAPI):
    init_db()
    yield

app = FastAPI(title="AI Studio Cinema API", version="0.4.1", lifespan=lifespan)
origins = [v.strip() for v in os.getenv("CORS_ORIGINS", "*").split(",") if v.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials="*" not in origins,
    allow_methods=["*"],
    allow_headers=["*"],
)

class AIDevelopRequest(BaseModel):
    instruction: str = Field(default="", max_length=3000)

@app.get("/health")
def health():
    return {
        "status": "ok",
        "service": "AI Studio Cinema API",
        "version": "0.4.1",
        "mode": "free_only_scaffold",
        "free_only": FREE_ONLY,
        "ai_generation": "requires_open_model_endpoint",
        "ai_director": ai_status(),
        "planning_engine": "deterministic_fallback_and_ai",
        "project_storage": "sqlite",
    }

@app.get("/api/ai/status")
def ai_engine_status():
    return ai_status()

@app.post("/api/ai/chat")
async def ai_director_chat(payload: ChatRequest):
    return await ai_chat(payload)

@app.get("/api/capabilities")
def capabilities():
    return CAPABILITIES

@app.post("/api/projects", response_model=Project, status_code=201)
def create_project(payload: CreateProject):
    project = Project(**payload.model_dump())
    return save_project(project)

@app.get("/api/projects", response_model=list[Project])
def list_projects():
    return read_projects()

@app.get("/api/projects/{project_id}", response_model=Project)
def get_project(project_id: str):
    project = read_project(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    return project

@app.post("/api/projects/{project_id}/plan", response_model=Project)
def plan_project(project_id: str):
    project = read_project(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    if project.stage not in (Stage.planning, Stage.scripting):
        raise HTTPException(409, "Planning is only available before production advances")
    project.plan = build_plan(project)
    project.status = "planned"
    return save_project(project)

@app.post("/api/projects/{project_id}/ai-develop", response_model=Project)
async def ai_develop(project_id: str, payload: AIDevelopRequest):
    project = read_project(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    if project.stage not in (Stage.planning, Stage.scripting):
        raise HTTPException(409, "AI development is only available before production advances")
    project.plan = await ai_develop_project(project, payload.instruction)
    project.status = "ai_draft_ready"
    return save_project(project)

@app.patch("/api/projects/{project_id}/plan", response_model=Project)
def update_project_plan(project_id: str, payload: UpdateProjectPlan):
    project = read_project(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    if project.stage not in (Stage.planning, Stage.scripting):
        raise HTTPException(409, "The screenplay can only be edited before production advances")
    try:
        project.plan = UpdateProjectPlan.validate_plan(payload.plan)
    except ValueError as exc:
        raise HTTPException(422, str(exc)) from exc
    project.status = "script_edited"
    return save_project(project)

@app.get("/api/projects/{project_id}/export/screenplay", response_class=PlainTextResponse)
def export_screenplay(project_id: str):
    """Export the approved screenplay draft as UTF-8 Markdown/plain text."""
    project = read_project(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    plan = project.plan
    if not isinstance(plan, dict):
        raise HTTPException(409, "لا يوجد سيناريو لتصديره بعد. أنشئ المخطط أولاً.")

    lines = [
        f"# {plan.get('title') or project.title}",
        "",
        f"**نوع المشروع:** {project.kind.value}",
        f"**اللغة:** {project.language}",
        "",
        "## الفكرة الرئيسية",
        str(plan.get("logline") or project.idea),
        "",
        "## الملخص",
        str(plan.get("synopsis") or ""),
        "",
        "## الشخصيات",
    ]
    for character in plan.get("characters", []):
        if not isinstance(character, dict):
            continue
        lines.extend([
            f"### {character.get('name', 'شخصية')}",
            f"- الدور: {character.get('role', '')}",
            f"- الوصف: {character.get('description', '')}",
            f"- الدافع: {character.get('motivation', '')}",
            "",
        ])

    lines.append("## المشاهد")
    for index, scene in enumerate(plan.get("scenes", []), 1):
        if not isinstance(scene, dict):
            continue
        lines.extend([
            f"### المشهد {scene.get('number', index)}: {scene.get('title', '')}",
            f"- المدة: {scene.get('duration_seconds', 0)} ثانية",
            f"- الملخص: {scene.get('summary', '')}",
            f"- الهدف الدرامي: {scene.get('purpose', '')}",
            f"- التوجيه البصري: {scene.get('visual_direction', '')}",
            f"- الصوت: {scene.get('audio_direction', '')}",
            "",
        ])

    return PlainTextResponse(
        "\n".join(lines).strip() + "\n",
        media_type="text/markdown; charset=utf-8",
        headers={"Content-Disposition": f'attachment; filename="screenplay-{project.id}.md"'},
    )


@app.post("/api/projects/{project_id}/render-video")
def render_project_video(project_id: str):
    """Render a free local storyboard animatic MP4 from the approved scene plan."""
    project = read_project(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    try:
        video_path = render_storyboard_video(project)
    except ValueError as exc:
        raise HTTPException(409, str(exc)) from exc
    except Exception as exc:
        raise HTTPException(500, f"تعذر إنشاء ملف الفيديو: {type(exc).__name__}") from exc
    return {
        "status": "ready",
        "kind": "storyboard_animatic",
        "message": "تم إنشاء فيديو معاينة متحرك من المشاهد. هذا ليس توليداً بصرياً بنموذج text-to-video بعد.",
        "video_url": f"/api/projects/{project_id}/video",
        "download_url": f"/api/projects/{project_id}/video",
        "duration_seconds": len(project.plan.get("scenes", [])) * 4,
    }

@app.get("/api/projects/{project_id}/video")
def get_project_video(project_id: str):
    project = read_project(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    safe_id = re.sub(r"[^a-zA-Z0-9_-]", "", str(project.id))
    video_path = Path("/tmp/ai-studio-cinema-videos") / f"{safe_id}.mp4"
    if not video_path.is_file():
        raise HTTPException(404, "لم يتم توليد الفيديو بعد.")
    return FileResponse(video_path, media_type="video/mp4",
                        filename=f"ai-studio-cinema-{safe_id}.mp4")

@app.post("/api/projects/{project_id}/advance", response_model=Project)
def advance_project(project_id: str):
    project = read_project(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    if project.stage in (Stage.review, Stage.approved, Stage.publishing, Stage.published):
        raise HTTPException(409, "Project is awaiting review or publication approval")
    project.stage = next_stage(project.stage)
    project.progress = stage_progress(project.stage)
    project.status = "processing"
    return save_project(project)

@app.post("/api/projects/{project_id}/approve-publish", response_model=Project)
def approve_publish(project_id: str):
    project = read_project(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    if project.stage != Stage.review:
        raise HTTPException(409, "Only reviewed projects can be approved")
    project.publish_approved = True
    project.stage = Stage.approved
    project.progress = 100
    project.status = "approved"
    return save_project(project)
