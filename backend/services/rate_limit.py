"""Простое ограничение частоты запросов по IP (скользящее окно 60 с).

Защищает бесплатную квоту Pl@ntNet от случайных или злонамеренных
повторов. Хранится в памяти процесса — для небольшого проекта этого достаточно.
"""
from __future__ import annotations

import time
from collections import deque
from threading import Lock
from typing import Deque, Dict

from services.errors import ApiError


class RateLimiter:
    def __init__(self, per_minute: int) -> None:
        self.per_minute = per_minute
        self._hits: Dict[str, Deque[float]] = {}
        self._lock = Lock()
        self._last_cleanup = time.monotonic()

    def check(self, key: str) -> None:
        if self.per_minute <= 0:
            return
        now = time.monotonic()
        with self._lock:
            if now - self._last_cleanup > 300:
                self._cleanup(now)
            hits = self._hits.setdefault(key, deque())
            while hits and now - hits[0] > 60:
                hits.popleft()
            if len(hits) >= self.per_minute:
                raise ApiError(
                    429,
                    "rate_limited",
                    "Слишком много запросов. Подождите минуту и попробуйте снова.",
                )
            hits.append(now)

    def _cleanup(self, now: float) -> None:
        for key in [k for k, v in self._hits.items() if not v or now - v[-1] > 60]:
            del self._hits[key]
        self._last_cleanup = now
