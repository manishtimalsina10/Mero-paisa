from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    environment: str = "development"

    database_url: str = "postgresql+psycopg://meropaisa:meropaisa@localhost:5432/meropaisa"

    jwt_secret_key: str = "change-me"
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 30
    # A year, not 30 days: the token rolls forward on every refresh, so in
    # practice this only matters if the app goes unopened for this long --
    # the intent is "stay logged in until the user logs out", not a short
    # session window.
    refresh_token_expire_days: int = 365

    storage_provider: str = "local"  # "local" (dev) or "s3" (MinIO/Backblaze B2/Cloudflare R2)
    storage_local_path: str = "./var/attachments"
    storage_endpoint_url: str = "http://localhost:9000"
    storage_access_key: str = "minioadmin"
    storage_secret_key: str = "minioadmin"
    storage_bucket: str = "meropaisa-attachments"
    storage_region: str = "us-east-1"

    speech_provider: str = "noop"
    google_speech_api_key: str = ""

    viber_bot_auth_token: str = ""
    whatsapp_verify_token: str = ""
    whatsapp_access_token: str = ""
    whatsapp_phone_number_id: str = ""
    whatsapp_app_secret: str = ""

    cors_allow_origins: str = "*"

    @property
    def cors_origins_list(self) -> list[str]:
        if self.cors_allow_origins == "*":
            return ["*"]
        return [origin.strip() for origin in self.cors_allow_origins.split(",") if origin.strip()]


settings = Settings()
