import json
import os
import sqlite3
from pathlib import Path
from .models import Project

DB_PATH = os.getenv("DATABASE_PATH", str(Path(__file__).resolve().parent.parent / "data" / "projects.db"))

def _connect():
    Path(DB_PATH).parent.mkdir(parents=True, exist_ok=True)
    connection = sqlite3.connect(DB_PATH, timeout=30)
    connection.row_factory = sqlite3.Row
    return connection

def init_db():
    with _connect() as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS projects (
                id TEXT PRIMARY KEY,
                created_at TEXT NOT NULL,
                data TEXT NOT NULL
            )
        """)
        conn.execute("CREATE INDEX IF NOT EXISTS idx_projects_created_at ON projects(created_at DESC)")

def save_project(project: Project) -> Project:
    payload = project.model_dump(mode="json")
    with _connect() as conn:
        conn.execute(
            "INSERT INTO projects (id, created_at, data) VALUES (?, ?, ?) "
            "ON CONFLICT(id) DO UPDATE SET created_at=excluded.created_at, data=excluded.data",
            (project.id, project.created_at.isoformat(), json.dumps(payload, ensure_ascii=False))
        )
    return project

def get_project(project_id: str):
    with _connect() as conn:
        row = conn.execute("SELECT data FROM projects WHERE id = ?", (project_id,)).fetchone()
    return Project.model_validate(json.loads(row["data"])) if row else None

def list_projects():
    with _connect() as conn:
        rows = conn.execute("SELECT data FROM projects ORDER BY created_at DESC").fetchall()
    return [Project.model_validate(json.loads(row["data"])) for row in rows]
