"""EcoVision Backend — FastAPI-сервер распознавания растений.

Локальный запуск:
    uvicorn main:app --host 0.0.0.0 --port 8000

Render:
    uvicorn main:app --host 0.0.0.0 --port $PORT
"""
from __future__ import annotations

import logging
import os
from contextlib import asynccontextmanager

import httpx
from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from config import settings
from routers import health, identify
from services.errors import ApiError
from services.rate_limit import RateLimiter

logging.basicConfig(level=settings.log_level, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
log = logging.getLogger("ecovision")


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.http = httpx.AsyncClient(
        timeout=httpx.Timeout(settings.plantnet_timeout, connect=10.0),
        limits=httpx.Limits(max_connections=20, max_keepalive_connections=10),
    )
    app.state.rate_limiter = RateLimiter(settings.rate_limit_per_minute)
    if not settings.plantnet_configured:
        log.warning("PLANTNET_API_KEY не задан — распознавание будет недоступно.")
    yield
    await app.state.http.aclose()


app = FastAPI(
    title="EcoVision API",
    version=settings.app_version,
    description="Сервер распознавания растений для мобильного приложения EcoVision (Pl@ntNet).",
    lifespan=lifespan,
)

app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["GET", "POST", "HEAD"], allow_headers=["*"])


def _error(status: int, code: str, message: str) -> JSONResponse:
    return JSONResponse(status_code=status, content={"success": False, "error": {"code": code, "message": message}})


@app.exception_handler(ApiError)
async def api_error_handler(_: Request, exc: ApiError) -> JSONResponse:
    return _error(exc.status_code, exc.code, exc.message)


@app.exception_handler(RequestValidationError)
async def validation_handler(_: Request, exc: RequestValidationError) -> JSONResponse:
    missing_image = any("image" in [str(p) for p in err.get("loc", [])] for err in exc.errors())
    if missing_image:
        return _error(422, "image_required", "Не передана фотография (поле image).")
    return _error(422, "invalid_request", "Некорректный запрос.")


@app.exception_handler(StarletteHTTPException)
async def http_error_handler(_: Request, exc: StarletteHTTPException) -> JSONResponse:
    messages = {404: "Ресурс не найден.", 405: "Метод не поддерживается."}
    return _error(exc.status_code, f"http_{exc.status_code}", messages.get(exc.status_code, str(exc.detail)))


@app.exception_handler(Exception)
async def unhandled_handler(_: Request, exc: Exception) -> JSONResponse:
    log.exception("Unhandled error: %s", type(exc).__name__)
    return _error(500, "internal_error", "Внутренняя ошибка сервера. Попробуйте позже.")


@app.get("/", include_in_schema=False)
async def root() -> dict:
    return {"name": "EcoVision API", "version": settings.app_version, "docs": "/docs", "health": "/health"}


app.include_router(health.router)
app.include_router(identify.router)


if __name__ == "__main__":
    import uvicorn

    uvicorn.run("main:app", host="0.0.0.0", port=int(os.getenv("PORT", "8000")))
