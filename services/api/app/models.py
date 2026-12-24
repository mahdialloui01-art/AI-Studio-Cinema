from datetime import datetime, timezone
from enum import Enum
from uuid import uuid4
from typing import Any
from pydantic import BaseModel, Field

class ProjectKind(str, Enum):
    film="film"
    series="series"
    advertisement="advertisement"
    short_video="short_video"
    documentary="documentary"
    other="other"

class Stage(str, Enum):
    planning="planning"
    scripting="scripting"
    storyboarding="storyboarding"
    assets="assets"
    video="video"
    audio="audio"
    editing="editing"
    quality_check="quality_check"
    review="review"
    approved="approved"
    publishing="publishing"
    published="published"
    failed="failed"

class CreateProject(BaseModel):
    idea: str = Field(min_length=5, max_length=5000)
    title: str = Field(default="مشروع جديد", max_length=160)
    kind: ProjectKind = ProjectKind.film
    language: str = "ar"
    target_minutes: int = Field(default=3, ge=1, le=180)

class Project(BaseModel):
    id: str = Field(default_factory=lambda: str(uuid4()))
    title: str
    idea: str
    kind: ProjectKind
    language: str
    target_minutes: int
    stage: Stage = Stage.planning
    progress: int = 0
    status: str = "queued"
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    publish_approved: bool = False
    estimated_cost: float | None = None
    plan: dict[str, Any] | None = None
