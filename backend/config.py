"""Конфигурация EcoVision Backend.

Все параметры читаются из переменных окружения. Для локального запуска
их можно положить в файл .env (он загружается автоматически и исключён из Git).
На Render переменные задаются в разделе Environment.
"""
from __future__ import annotations

import os
from dataclasses import dataclass, field

from dotenv import load_dotenv

load_dotenv()


def _str(name: str, default: str = "") -> str:
    return os.getenv(name, default).strip()


def _int(name: str, default: int) -> int:
    try:
        return int(os.getenv(name, str(default)))
    except ValueError:
        return default


def _float(name: str, default: float) -> float:
    try:
        return float(os.getenv(name, str(default)))
    except ValueError:
        return default


def _bool(name: str, default: bool) -> bool:
    value = os.getenv(name)
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


@dataclass(frozen=True)
class Settings:
    app_version: str = "1.0.0"
    plantnet_api_key: str = field(default_factory=lambda: _str("PLANTNET_API_KEY"))
    plantnet_base_url: str = field(
        default_factory=lambda: _str("PLANTNET_BASE_URL", "https://my-api.plantnet.org").rstrip("/")
    )
    plantnet_project: str = field(default_factory=lambda: _str("PLANTNET_PROJECT", "all"))
    plantnet_lang: str = field(default_factory=lambda: _str("PLANTNET_LANG", "ru"))
    plantnet_nb_results: int = field(default_factory=lambda: max(1, min(_int("PLANTNET_NB_RESULTS", 5), 10)))
    plantnet_timeout: float = field(default_factory=lambda: _float("PLANTNET_TIMEOUT", 40.0))
    max_image_mb: float = field(default_factory=lambda: _float("MAX_IMAGE_MB", 8.0))
    enable_wikipedia: bool = field(default_factory=lambda: _bool("ENABLE_WIKIPEDIA", True))
    wikipedia_lang: str = field(default_factory=lambda: _str("WIKIPEDIA_LANG", "ru"))
    wikipedia_timeout: float = field(default_factory=lambda: _float("WIKIPEDIA_TIMEOUT", 6.0))
    rate_limit_per_minute: int = field(default_factory=lambda: _int("RATE_LIMIT_PER_MINUTE", 20))
    log_level: str = field(default_factory=lambda: _str("LOG_LEVEL", "INFO").upper())

    @property
    def max_image_bytes(self) -> int:
        return int(self.max_image_mb * 1024 * 1024)

    @property
    def plantnet_configured(self) -> bool:
        return bool(self.plantnet_api_key)


settings = Settings()
