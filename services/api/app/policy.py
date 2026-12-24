"""Product-level guardrails for the free-only edition."""
FREE_ONLY = True
PAID_PROVIDERS_ENABLED = False
AUTOMATIC_BILLING_ENABLED = False
YOUTUBE_PUBLISH_REQUIRES_APPROVAL = True

CAPABILITIES = {
    "free_only": FREE_ONLY,
    "paid_providers_enabled": PAID_PROVIDERS_ENABLED,
    "automatic_billing_enabled": AUTOMATIC_BILLING_ENABLED,
    "youtube_publish_requires_explicit_approval": YOUTUBE_PUBLISH_REQUIRES_APPROVAL,
    "modules": {
        "project_management": "available",
        "text_planning": "deterministic_outline_template",
        "text_generation": "open_model_adapter_requires_configuration",
        "ai_director_chat": "open_model_adapter_requires_configuration",
        "image_generation": "not_integrated",
        "video_generation": "not_integrated",
        "voice_generation": "not_integrated",
        "music_generation": "not_integrated",
        "editing": "not_integrated",
        "quality_check": "not_integrated",
    },
    "when_free_compute_is_unavailable": "queue_or_pause_without_charging",
}
