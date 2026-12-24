"""Product-level guardrails for the free-only edition.

This module does not provide AI generation. It makes the current product policy
explicit so paid integrations cannot be enabled accidentally by the scaffold.
"""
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
        "text_generation": "not_integrated",
        "image_generation": "not_integrated",
        "video_generation": "not_integrated",
        "voice_generation": "not_integrated",
        "music_generation": "not_integrated",
        "editing": "not_integrated",
        "quality_check": "not_integrated",
    },
    "when_free_compute_is_unavailable": "queue_or_pause_without_charging",
}
