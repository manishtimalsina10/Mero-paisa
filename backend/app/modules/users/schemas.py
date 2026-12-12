from pydantic import BaseModel, Field

from app.modules.auth.models import CalendarPreference, Language, ThemePreference


class UpdateProfileRequest(BaseModel):
    full_name: str | None = Field(default=None, min_length=1, max_length=150)


class UpdatePreferencesRequest(BaseModel):
    preferred_language: Language | None = None
    preferred_calendar: CalendarPreference | None = None
    theme: ThemePreference | None = None
