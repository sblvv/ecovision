"""Дополнительные сведения о растении из проверяемых источников.

Используются только данные, которые действительно пришли из источника:
- Pl@ntNet: семейство, род, статус МСОП (IUCN);
- Википедия (REST API): краткое описание и, при отсутствии, русское название.

Если источник недоступен, характеристика просто не показывается —
сервер ничего не придумывает.
"""
from __future__ import annotations

import logging
import re
from typing import Optional
from urllib.parse import quote

import httpx

from config import settings
from models.schemas import PlantDescription, PlantDetail, PlantMatch, SourceLink
from services.plantnet import iucn_label

log = logging.getLogger("ecovision.enrichment")
_CYRILLIC_RE = re.compile(r"[а-яё]", re.IGNORECASE)
_HEADERS = {"User-Agent": "EcoVision/1.0 (plant identification app; contact via repository)"}


async def wikipedia_summary(client: httpx.AsyncClient, scientific_name: str) -> Optional[dict]:
    if not settings.enable_wikipedia:
        return None
    langs = [settings.wikipedia_lang] + (["en"] if settings.wikipedia_lang != "en" else [])
    for lang in langs:
        url = f"https://{lang}.wikipedia.org/api/rest_v1/page/summary/{quote(scientific_name.replace(' ', '_'))}"
        try:
            response = await client.get(
                url, headers=_HEADERS, timeout=settings.wikipedia_timeout, follow_redirects=True
            )
        except httpx.HTTPError as exc:
            log.info("Wikipedia (%s) unavailable: %s", lang, exc)
            continue
        if response.status_code != 200:
            continue
        data = response.json()
        if data.get("type") == "disambiguation" or not data.get("extract"):
            continue
        data["_lang"] = lang
        return data
    return None


def build_details(match: PlantMatch) -> list[PlantDetail]:
    details: list[PlantDetail] = []
    if match.family:
        details.append(PlantDetail(key="family", title="Семейство", value=match.family, source="Pl@ntNet"))
    if match.genus:
        details.append(PlantDetail(key="genus", title="Род", value=match.genus, source="Pl@ntNet"))
    label = iucn_label(match.iucn_category)
    if label:
        details.append(
            PlantDetail(key="conservation", title="Природоохранный статус", value=label, source="МСОП (IUCN) через Pl@ntNet")
        )
    shown = (match.russian_name or "").lower()
    others = [n for n in match.common_names if n.lower() != shown][:3]
    if others:
        details.append(
            PlantDetail(key="other_names", title="Другие названия", value=", ".join(others), source="Pl@ntNet")
        )
    return details


def build_warnings(match: PlantMatch) -> list[str]:
    warnings: list[str] = []
    if match.iucn_category and match.iucn_category.upper() in {"CR", "EN", "VU"}:
        warnings.append(
            "Вид находится под угрозой по оценке МСОП. Пожалуйста, не срывайте и не выкапывайте растение."
        )
    return warnings


def apply_wikipedia(match: PlantMatch, wiki: Optional[dict]) -> tuple[Optional[PlantDescription], list[SourceLink]]:
    links: list[SourceLink] = []
    if match.gbif_id:
        links.append(SourceLink(title="GBIF", url=f"https://www.gbif.org/species/{match.gbif_id}"))
    if match.powo_id:
        links.append(SourceLink(title="Plants of the World Online", url=f"https://powo.science.kew.org/taxon/urn:lsid:ipni.org:names:{match.powo_id}"))
    if not wiki:
        return None, links

    page_url = ((wiki.get("content_urls") or {}).get("mobile") or {}).get("page") or (
        (wiki.get("content_urls") or {}).get("desktop") or {}
    ).get("page")
    title = (wiki.get("title") or "").strip()
    if not match.russian_name and wiki.get("_lang") == "ru" and title and _CYRILLIC_RE.search(title):
        match.russian_name = title
        match.display_name = title
    extract = (wiki.get("extract") or "").strip()
    if len(extract) > 900:
        cut = extract[:900]
        extract = cut[: cut.rfind(".") + 1] or cut + "…"
    description = PlantDescription(
        text=extract,
        source="Википедия" if wiki.get("_lang") == "ru" else "Wikipedia (en)",
        url=page_url,
    )
    if page_url:
        links.insert(0, SourceLink(title="Википедия", url=page_url))
    return description, links
