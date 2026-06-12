"""App settings — Gemini + MySQL configuration.

Configuration pattern ported from TheHighers `backend/app/config.py`:
pydantic-settings with an optional .env next to the backend root. The Gemini
client supports two auth modes — Developer API key (default for local dev) or
Vertex AI (set ``use_vertex=true`` + ``gcp_project_id``), matching TheHighers'
production setup.
"""
import os
from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

BASE_DIR = Path(__file__).resolve().parent.parent
ENV_FILE = BASE_DIR / ".env"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=str(ENV_FILE) if ENV_FILE.exists() else ".env",
        extra="ignore",
    )

    # --- Gemini (cloud fallback path) ---
    gemini_api_key: str | None = None
    # gemini-2.5-flash is the production-safe Flash id (see DECISIONS.md D-002).
    gemini_model_flash: str = "gemini-2.5-flash"
    use_vertex: bool = False
    gcp_project_id: str | None = None
    gcp_region: str = "us-central1"
    google_application_credentials: str | None = None

    # --- Database ---
    database_url: str = "mysql+aiomysql://trips:trips@localhost:3306/tripsuggest"
    # Cloud Run → Cloud SQL connects via unix socket (/cloudsql/<conn-name>);
    # when set, the host portion of database_url is ignored by the driver.
    database_unix_socket: str | None = None
    # Compose relies on infra/mysql/init.sql; create_all is for dev/test convenience.
    auto_create_tables: bool = True

    # --- Generation limits ---
    max_output_tokens: int = 8192
    generation_temperature: float = 0.6

    # --- Misc ---
    log_level: str = "INFO"
    cors_allowed_origins: str = "*"

    def __init__(self, **values):
        super().__init__(**values)
        if self.google_application_credentials and not os.environ.get(
            "GOOGLE_APPLICATION_CREDENTIALS"
        ):
            os.environ["GOOGLE_APPLICATION_CREDENTIALS"] = (
                self.google_application_credentials
            )

    @property
    def generation_configured(self) -> bool:
        """True when at least one Gemini auth mode is usable."""
        if self.use_vertex:
            return bool(self.gcp_project_id)
        return bool(self.gemini_api_key)

    @property
    def cors_origins_list(self) -> list[str]:
        return [o.strip() for o in self.cors_allowed_origins.split(",") if o.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
