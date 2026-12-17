from __future__ import annotations

import asyncio
from typing import Optional

from fastapi import APIRouter, File, Form, Query, Request, UploadFile

from config import settings
from models.schemas import ErrorResponse, IdentifyResponse, ProjectsResponse
from services import enrichment, plantnet
from services.errors import ApiError
from services.images import read_image

router = APIRouter(prefix="/api/v1", tags=["identification"])

ALLOWED_ORGANS = {"auto", "leaf", "flower", "fruit", "bark", "habit", "other"}
DISCLAIMER = (
    "Распознавание выполняется нейросетью Pl@ntNet и может быть неточным. "
    "Не используйте результат как единственное основание для решений о съедобности или безопасности растения."
)


def _client_ip(request: Request) -> str:
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


@router.post(
    "/identify",
    response_model=IdentifyResponse,
    responses={400: {"model": ErrorResponse}, 404: {"model": ErrorResponse}, 413: {"model": ErrorResponse},
               415: {"model": ErrorResponse}, 422: {"model": ErrorResponse}, 429: {"model": ErrorResponse},
               502: {"model": ErrorResponse}, 503: {"model": ErrorResponse}, 504: {"model": ErrorResponse}},
    summary="Распознать растение по фотографии",
)
async def identify(
    request: Request,
    image: UploadFile = File(..., description="Фотография растения (JPEG, PNG или WebP)"),
    organ: str = Form("auto", description="Часть растения: auto, leaf, flower, fruit, bark, habit, other"),
    project: Optional[str] = Form(None, description="Набор данных Pl@ntNet, по умолчанию all"),
) -> IdentifyResponse:
    request.app.state.rate_limiter.check(_client_ip(request))
    organ = (organ or "auto").strip().lower()
    if organ not in ALLOWED_ORGANS:
        raise ApiError(422, "invalid_organ", "Некорректное значение параметра organ.")
    project_id = plantnet.validate_project(project)

    try:
        data, mime = await read_image(image)
    finally:
        await image.close()  # удаляет временный файл загрузки, если он был создан

    client = request.app.state.http
    try:
        matches, remaining = await plantnet.identify(client, data, mime, organ, project_id)
    finally:
        del data  # фото не сохраняется на сервере

    best = matches[0]
    wiki = None
    try:
        wiki = await asyncio.wait_for(
            enrichment.wikipedia_summary(client, best.scientific_name), timeout=settings.wikipedia_timeout + 2
        )
    except Exception:  # дополнительные сведения необязательны
        wiki = None

    description, links = enrichment.apply_wikipedia(best, wiki)
    return IdentifyResponse(
        best_match=best,
        alternatives=matches[1:],
        description=description,
        details=enrichment.build_details(best),
        warnings=enrichment.build_warnings(best),
        links=links,
        project=project_id,
        remaining_requests=remaining,
        disclaimer=DISCLAIMER,
    )


@router.get("/projects", response_model=ProjectsResponse, summary="Доступные наборы данных Pl@ntNet")
async def projects(request: Request) -> ProjectsResponse:
    items = await plantnet.list_projects(request.app.state.http)
    return ProjectsResponse(default=settings.plantnet_project, projects=items)
