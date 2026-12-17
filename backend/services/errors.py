from __future__ import annotations


class ApiError(Exception):
    """Ошибка, которая возвращается клиенту в едином формате ErrorResponse."""

    def __init__(self, status_code: int, code: str, message: str) -> None:
        super().__init__(message)
        self.status_code = status_code
        self.code = code
        self.message = message
