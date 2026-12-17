"""Проверка загружаемых изображений.

Фотография читается в память с ограничением размера и никуда не
сохраняется. Временный файл, который создаёт Starlette для больших
загрузок, удаляется при закрытии UploadFile (см. routers/identify.py).
"""
from __future__ import annotations

from fastapi import UploadFile

from config import settings
from services.errors import ApiError

_CHUNK = 256 * 1024


def detect_mime(data: bytes) -> str | None:
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    return None


async def read_image(upload: UploadFile) -> tuple[bytes, str]:
    limit = settings.max_image_bytes
    buffer = bytearray()
    while True:
        chunk = await upload.read(_CHUNK)
        if not chunk:
            break
        buffer.extend(chunk)
        if len(buffer) > limit:
            raise ApiError(
                413,
                "image_too_large",
                f"Фотография слишком большая. Максимальный размер — {settings.max_image_mb:g} МБ.",
            )
    if not buffer:
        raise ApiError(422, "empty_image", "Файл изображения пустой.")
    data = bytes(buffer)
    mime = detect_mime(data)
    if mime is None:
        raise ApiError(
            415,
            "unsupported_format",
            "Неподдерживаемый формат. Загрузите фотографию в формате JPEG, PNG или WebP.",
        )
    return data, mime
