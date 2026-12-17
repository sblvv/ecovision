from datetime import datetime, timezone

from fastapi import APIRouter

from config import settings
from models.schemas import HealthResponse

router = APIRouter(tags=["service"])


@router.get("/health", response_model=HealthResponse, summary="Проверка работоспособности")
async def health() -> HealthResponse:
    return HealthResponse(
        status="ok",
        version=settings.app_version,
        plantnet_configured=settings.plantnet_configured,
        server_time=datetime.now(timezone.utc).isoformat(),
    )


@router.head("/health", include_in_schema=False)
async def health_head() -> None:
    return None
