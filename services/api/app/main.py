import os
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from .models import CreateProject, Project, Stage
from .orchestrator import next_stage, stage_progress
from .policy import CAPABILITIES, FREE_ONLY

app = FastAPI(title="AI Studio Cinema API", version="0.1.0")
origins = [v.strip() for v in os.getenv("CORS_ORIGINS", "*").split(",") if v.strip()]
app.add_middleware(CORSMiddleware, allow_origins=origins, allow_credentials=True, allow_methods=["*"], allow_headers=["*"])
PROJECTS: dict[str, Project] = {}

@app.get("/health")
def health():
    return {"status":"ok","service":"AI Studio Cinema API","mode":"free_only_scaffold","free_only":FREE_ONLY,"ai_generation":"not_integrated"}

@app.get("/api/capabilities")
def capabilities():
    """Expose honest feature status and the no-paid-services policy."""
    return CAPABILITIES

@app.post("/api/projects", response_model=Project, status_code=201)
def create_project(payload: CreateProject):
    project = Project(**payload.model_dump())
    PROJECTS[project.id] = project
    return project

@app.get("/api/projects", response_model=list[Project])
def list_projects():
    return sorted(PROJECTS.values(), key=lambda p: p.created_at, reverse=True)

@app.get("/api/projects/{project_id}", response_model=Project)
def get_project(project_id: str):
    project = PROJECTS.get(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    return project

@app.post("/api/projects/{project_id}/advance", response_model=Project)
def advance_project(project_id: str):
    project = PROJECTS.get(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    if project.stage in (Stage.review, Stage.approved, Stage.publishing, Stage.published):
        raise HTTPException(409, "Project is awaiting review or publication approval")
    project.stage = next_stage(project.stage)
    project.progress = stage_progress(project.stage)
    project.status = "processing"
    return project

@app.post("/api/projects/{project_id}/approve-publish", response_model=Project)
def approve_publish(project_id: str):
    project = PROJECTS.get(project_id)
    if project is None:
        raise HTTPException(404, "Project not found")
    if project.stage != Stage.review:
        raise HTTPException(409, "Only reviewed projects can be approved")
    project.publish_approved = True
    project.stage = Stage.approved
    project.progress = 100
    project.status = "approved"
    return project
