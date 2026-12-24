from pathlib import Path
import math
import re

import imageio_ffmpeg
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUTPUT_DIR = Path("/tmp/ai-studio-cinema-videos")
WIDTH, HEIGHT, FPS = 640, 360, 12
SECONDS_PER_SCENE = 4
MAX_SCENES = 12

def _font(size: int):
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf",
    ]
    for candidate in candidates:
        if Path(candidate).exists():
            return ImageFont.truetype(candidate, size=size)
    return ImageFont.load_default()

def _draw_text(draw, xy, text, font, fill, spacing=8):
    text = str(text or "").strip()
    if not text:
        return
    try:
        draw.multiline_text(xy, text, font=font, fill=fill, spacing=spacing,
                            direction="rtl" if re.search(r"[\\u0600-\\u06ff]", text) else "ltr",
                            align="right" if re.search(r"[\\u0600-\\u06ff]", text) else "left")
    except (TypeError, ValueError):
        draw.multiline_text(xy, text, font=font, fill=fill, spacing=spacing)

def _frame(project_title, scene, index, total, frame_index, frame_count):
    image = Image.new("RGB", (WIDTH, HEIGHT), (9, 13, 27))
    draw = ImageDraw.Draw(image)
    # Subtle animated light bands make this an MP4 animatic, not a static slide export.
    pulse = int(12 + 10 * (0.5 + 0.5 * math.sin(frame_index / max(frame_count, 1) * math.pi * 2)))
    draw.ellipse((WIDTH - 240 - pulse, -150, WIDTH + 80, 170),
                 fill=(22, 35 + pulse, 67))
    draw.ellipse((-170, HEIGHT - 130, 180, HEIGHT + 170),
                 fill=(31, 24, 57))
    draw.rectangle((28, 28, WIDTH - 28, HEIGHT - 28), outline=(65, 78, 112), width=2)
    draw.text((48, 42), "AI STUDIO CINEMA  •  STORYBOARD VIDEO",
              font=_font(12), fill=(130, 190, 255))
    _draw_text(draw, (48, 82), project_title[:90], _font(23), (245, 247, 255))
    draw.line((48, 124, WIDTH - 48, 124), fill=(67, 82, 120), width=2)
    title = scene.get("title") or f"Scene {index + 1}"
    summary = scene.get("summary") or scene.get("visual_direction") or scene.get("purpose") or ""
    _draw_text(draw, (48, 148), f"{index + 1:02d}  |  {title}", _font(20), (255, 207, 112))
    # Keep the summary short enough for a clean storyboard frame.
    _draw_text(draw, (48, 196), str(summary)[:230], _font(15), (222, 229, 242), spacing=7)
    draw.rectangle((48, HEIGHT - 58, WIDTH - 48, HEIGHT - 50), fill=(38, 48, 72))
    progress = (index + (frame_index + 1) / max(frame_count, 1)) / max(total, 1)
    draw.rectangle((48, HEIGHT - 58, 48 + int((WIDTH - 96) * progress), HEIGHT - 50),
                   fill=(73, 174, 255))
    draw.text((48, HEIGHT - 42), f"SCENE {index + 1}/{total}  •  PREVIEW / ANIMATIC",
              font=_font(10), fill=(142, 157, 185))
    return np.asarray(image, dtype=np.uint8)

def render_storyboard_video(project):
    plan = project.plan if isinstance(project.plan, dict) else {}
    scenes = plan.get("scenes") if isinstance(plan.get("scenes"), list) else []
    scenes = [s for s in scenes if isinstance(s, dict)][:MAX_SCENES]
    if not scenes:
        raise ValueError("أنشئ مخطط المشاهد أولاً قبل توليد الفيديو.")
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    safe_id = re.sub(r"[^a-zA-Z0-9_-]", "", str(project.id))
    if not safe_id:
        raise ValueError("معرّف المشروع غير صالح.")
    output_path = OUTPUT_DIR / f"{safe_id}.mp4"
    ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    writer = imageio_ffmpeg.write_frames(
        str(output_path), (WIDTH, HEIGHT), fps=FPS,
        codec="libx264", quality=7, pix_fmt_in="rgb24",
        pix_fmt_out="yuv420p", macro_block_size=16,
    )
    writer.send(None)
    try:
        for index, scene in enumerate(scenes):
            frame_count = SECONDS_PER_SCENE * FPS
            for frame_index in range(frame_count):
                writer.send(_frame(
                    plan.get("title") or project.title,
                    scene, index, len(scenes), frame_index, frame_count
                ))
    finally:
        writer.close()
    return output_path
