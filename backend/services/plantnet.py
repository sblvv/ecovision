"""Интеграция с официальным Pl@ntNet API (v2).

Документация: https://my.plantnet.org/doc/openapi

Ключ API добавляется только здесь, на стороне сервера, и никогда не
возвращается клиенту и не пишется в логи.
"""
from __future__ import annotations

import logging
import re
from typing import Any, Optional

import httpx

from config import settings
from models.schemas import PlantMatch, Project, ReferenceImage
from services.errors import ApiError

log = logging.getLogger("ecovision.plantnet")

_PROJECT_RE = re.compile(r"^[a-z0-9\-]{1,40}$")
_CYRILLIC_RE = re.compile(r"[а-яё]", re.IGNORECASE)
_IUCN = {
    "EX": "Исчез (EX)",
    "EW": "Исчез в дикой природе (EW)",
    "CR": "На грани исчезновения (CR)",
    "EN": "Под угрозой исчезновения (EN)",
    "VU": "Уязвимый вид (VU)",
    "NT": "Близок к уязвимому положению (NT)",
    "LC": "Вызывает наименьшие опасения (LC)",
    "DD": "Недостаточно данных (DD)",
    "NE": "Не оценивался (NE)",
}


def iucn_label(category: Optional[str]) -> Optional[str]:
    if not category:
        return None
    return _IUCN.get(category.upper(), category)


def validate_project(project: Optional[str]) -> str:
    project = (project or settings.plantnet_project or "all").strip().lower()
    if not _PROJECT_RE.match(project):
        raise ApiError(422, "invalid_project", "Некорректный набор данных для распознавания.")
    return project


def _ensure_key() -> None:
    if not settings.plantnet_configured:
        raise ApiError(
            503,
            "server_not_configured",
            "Сервер не настроен: не задан ключ Pl@ntNet API (PLANTNET_API_KEY).",
        )


def _mask(text: str) -> str:
    if settings.plantnet_api_key:
        text = text.replace(settings.plantnet_api_key, "***")
    return text


async def identify(
    client: httpx.AsyncClient,
    image: bytes,
    mime: str,
    organ: str,
    project: str,
) -> tuple[list[PlantMatch], Optional[int]]:
    _ensure_key()
    ext = {"image/jpeg": "jpg", "image/png": "png", "image/webp": "webp"}[mime]
    url = f"{settings.plantnet_base_url}/v2/identify/{project}"
    params = {
        "api-key": settings.plantnet_api_key,
        "include-related-images": "true",
        "nb-results": str(settings.plantnet_nb_results),
        "lang": settings.plantnet_lang,
        "no-reject": "false",
    }
    files = [("images", (f"photo.{ext}", image, mime))]
    data = {"organs": organ}

    try:
        response = await client.post(
            url, params=params, files=files, data=data, timeout=settings.plantnet_timeout
        )
    except httpx.TimeoutException:
        raise ApiError(504, "plantnet_timeout", "Сервис распознавания отвечает слишком долго. Попробуйте ещё раз.")
    except httpx.HTTPError as exc:
        log.warning("Pl@ntNet network error: %s", _mask(str(exc)))
        raise ApiError(502, "plantnet_unavailable", "Сервис распознавания временно недоступен. Попробуйте позже.")

    status = response.status_code
    if status == 404:
        raise ApiError(
            404,
            "not_recognized",
            "Не удалось распознать растение. Попробуйте сфотографировать лист, цветок или плод крупнее и при хорошем освещении.",
        )
    if status in (401, 403):
        log.error("Pl@ntNet rejected API key (HTTP %s)", status)
        raise ApiError(502, "plantnet_auth", "Ошибка доступа к сервису распознавания. Проверьте ключ API на сервере.")
    if status == 429:
        raise ApiError(429, "plantnet_quota", "Исчерпан лимит запросов к сервису распознавания. Попробуйте позже.")
    if status == 413:
        raise ApiError(413, "image_too_large", "Фотография слишком большая для сервиса распознавания.")
    if status == 415:
        raise ApiError(415, "unsupported_format", "Сервис распознавания не принял формат изображения.")
    if status == 400:
        log.warning("Pl@ntNet 400: %s", _mask(response.text[:300]))
        raise ApiError(400, "plantnet_bad_request", "Сервис распознавания отклонил запрос. Попробуйте другую фотографию.")
    if status >= 400:
        log.warning("Pl@ntNet HTTP %s: %s", status, _mask(response.text[:300]))
        raise ApiError(502, "plantnet_error", "Сервис распознавания вернул ошибку. Попробуйте позже.")

    try:
        payload = response.json()
    except ValueError:
        raise ApiError(502, "plantnet_bad_response", "Сервис распознавания вернул некорректный ответ.")

    matches = [m for m in (_parse_result(r) for r in payload.get("results") or []) if m]
    if not matches:
        raise ApiError(404, "not_recognized", "Не удалось распознать растение на этой фотографии.")
    matches.sort(key=lambda m: m.score, reverse=True)
    remaining = payload.get("remainingIdentificationRequests")
    return matches, remaining if isinstance(remaining, int) else None


def _parse_result(result: dict[str, Any]) -> Optional[PlantMatch]:
    species = result.get("species") or {}
    name = (species.get("scientificNameWithoutAuthor") or "").strip()
    if not name:
        return None
    author = (species.get("scientificNameAuthorship") or "").strip()
    common = [c.strip() for c in species.get("commonNames") or [] if isinstance(c, str) and c.strip()]
    russian = next((c for c in common if _CYRILLIC_RE.search(c)), None)
    if russian:
        russian = russian[:1].upper() + russian[1:]

    def _id(obj: Any) -> Optional[str]:
        if isinstance(obj, dict) and obj.get("id") is not None:
            return str(obj["id"])
        return None

    iucn = result.get("iucn") if isinstance(result.get("iucn"), dict) else {}
    images: list[ReferenceImage] = []
    for img in (result.get("images") or [])[:6]:
        urls = img.get("url") or {}
        main = urls.get("m") or urls.get("o")
        if not main:
            continue
        images.append(
            ReferenceImage(
                url=main,
                thumbnail_url=urls.get("s") or main,
                organ=img.get("organ"),
                author=img.get("author"),
                license=img.get("license"),
            )
        )

    try:
        score = float(result.get("score") or 0.0)
    except (TypeError, ValueError):
        score = 0.0

    return PlantMatch(
        scientific_name=name,
        scientific_name_full=f"{name} {author}".strip(),
        common_names=common[:5],
        russian_name=russian,
        display_name=russian or name,
        genus=((species.get("genus") or {}).get("scientificNameWithoutAuthor") or None),
        family=((species.get("family") or {}).get("scientificNameWithoutAuthor") or None),
        score=max(0.0, min(score, 1.0)),
        gbif_id=_id(result.get("gbif")),
        powo_id=_id(result.get("powo")),
        iucn_category=(iucn.get("category") or None),
        images=images,
    )


async def list_projects(client: httpx.AsyncClient) -> list[Project]:
    _ensure_key()
    try:
        response = await client.get(
            f"{settings.plantnet_base_url}/v2/projects",
            params={"api-key": settings.plantnet_api_key, "lang": settings.plantnet_lang},
            timeout=15,
        )
    except httpx.HTTPError:
        raise ApiError(502, "plantnet_unavailable", "Не удалось получить список наборов данных.")
    if response.status_code >= 400:
        raise ApiError(502, "plantnet_error", "Не удалось получить список наборов данных.")
    projects = []
    for item in response.json() or []:
        if not isinstance(item, dict) or not item.get("id"):
            continue
        projects.append(
            Project(
                id=str(item["id"]),
                title=str(item.get("title") or item["id"]),
                description=item.get("description"),
                species_count=item.get("speciesCount"),
            )
        )
    return projects
