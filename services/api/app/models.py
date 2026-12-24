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


class UpdateProjectPlan(BaseModel):
    plan: dict[str, Any]

    @classmethod
    def validate_plan(cls, plan: dict[str, Any]) -> dict[str, Any]:
        import copy
        data = copy.deepcopy(plan)
        for key in ("title", "logline", "synopsis"):
            value = data.get(key)
            if not isinstance(value, str) or not value.strip() or len(value) > 12000:
                raise ValueError(f"plan.{key} must be a non-empty string of at most 12000 characters")
        characters = data.get("characters")
        scenes = data.get("scenes")
        if not isinstance(characters, list) or not 1 <= len(characters) <= 20:
            raise ValueError("plan.characters must contain between 1 and 20 characters")
        if not isinstance(scenes, list) or not 1 <= len(scenes) <= 80:
            raise ValueError("plan.scenes must contain between 1 and 80 scenes")
        for index, character in enumerate(characters, 1):
            if not isinstance(character, dict):
                raise ValueError(f"Character {index} must be an object")
            for key in ("name", "role"):
                if not isinstance(character.get(key), str) or not character[key].strip() or len(character[key]) > 300:
                    raise ValueError(f"Character {index}: {key} is required")
            for key in ("description", "motivation"):
                if key in character and (not isinstance(character[key], str) or len(character[key]) > 5000):
                    raise ValueError(f"Character {index}: invalid {key}")
        total = 0
        for index, scene in enumerate(scenes, 1):
            if not isinstance(scene, dict):
                raise ValueError(f"Scene {index} must be an object")
            if not isinstance(scene.get("title"), str) or not scene["title"].strip() or len(scene["title"]) > 300:
                raise ValueError(f"Scene {index}: title is required")
            duration = scene.get("duration_seconds")
            if isinstance(duration, bool) or not isinstance(duration, int) or not 1 <= duration <= 36000:
                raise ValueError(f"Scene {index}: duration_seconds must be between 1 and 36000")
            for key in ("summary", "purpose", "visual_direction", "audio_direction"):
                if key in scene and (not isinstance(scene[key], str) or len(scene[key]) > 12000):
                    raise ValueError(f"Scene {index}: invalid {key}")
            scene["number"] = index
            total += duration
        data["scene_count"] = len(scenes)
        data["target_duration_seconds"] = total
        return data
