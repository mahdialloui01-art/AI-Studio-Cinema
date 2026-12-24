from .models import Stage

PIPELINE = [
    Stage.planning, Stage.scripting, Stage.storyboarding, Stage.assets,
    Stage.video, Stage.audio, Stage.editing, Stage.quality_check, Stage.review
]

def stage_progress(stage: Stage) -> int:
    if stage in (Stage.approved, Stage.publishing, Stage.published):
        return 100
    if stage == Stage.failed:
        return 0
    try:
        return round(100 * PIPELINE.index(stage) / (len(PIPELINE) - 1))
    except ValueError:
        return 0

def next_stage(stage: Stage) -> Stage:
    if stage not in PIPELINE:
        return stage
    return PIPELINE[min(PIPELINE.index(stage) + 1, len(PIPELINE) - 1)]
