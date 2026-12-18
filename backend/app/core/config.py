import os
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path


def _load_env_file() -> None:
    """Loads key=value pairs from backend/.env if present without overriding env vars."""
    env_path = Path(__file__).resolve().parents[2] / ".env"
    if not env_path.is_file():
        return
    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip().strip('"').strip("'")
        if key and key not in os.environ:
            os.environ[key] = value


@dataclass(frozen=True)
class Settings:
    """Runtime settings for the AthletiQ FastAPI backend."""

    app_title: str = "AthletiQ API"
    app_description: str = (
        "Backend for the AthletiQ Athletic Performance Improvement Platform"
    )
    app_version: str = "1.0.0"
    firebase_project_id: str = "athletiq-ad468"
    firebase_credentials_path: str | None = None
    firebase_credentials_json: str | None = None
    cors_origins: tuple[str, ...] = ("*",)


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    """Returns cached application settings loaded from environment variables."""
    _load_env_file()
    raw_origins = os.getenv("CORS_ORIGINS", "*").strip()
    origins = tuple(
        origin.strip() for origin in raw_origins.split(",") if origin.strip()
    ) or ("*",)

    creds_path = (
        os.getenv("FIREBASE_CREDENTIALS_PATH")
        or os.getenv("GOOGLE_APPLICATION_CREDENTIALS")
        or None
    )
    if creds_path is not None:
        creds_path = creds_path.strip() or None

    creds_json = os.getenv("FIREBASE_CREDENTIALS_JSON")
    if creds_json is not None:
        creds_json = creds_json.strip() or None

    project_id = os.getenv("FIREBASE_PROJECT_ID", "athletiq-ad468").strip()

    return Settings(
        firebase_project_id=project_id or "athletiq-ad468",
        firebase_credentials_path=creds_path,
        firebase_credentials_json=creds_json,
        cors_origins=origins,
    )
