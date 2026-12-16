from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    database_url: str = "sqlite:///./speechcoach.db"
    jwt_secret: str = "dev-secret-change-in-production"
    jwt_algorithm: str = "HS256"
    voice_provider_mode: str = "cloud"  # "mock" | "cloud" | "local"
    llm_provider: str = "google_genai"
    llm_model: str = "gemini-3.5-flash-lite"
    gemini_api_key: str = ""
    gemini_live_model: str = "gemini-4-live"
    debug_audio_dump_dir: str = "audio_dumps"

    model_config = SettingsConfigDict(
        env_prefix="SPEECHCOACH_",
        env_file=Path(__file__).resolve().parents[1] / ".env",
        extra="ignore",
    )


settings = Settings()
