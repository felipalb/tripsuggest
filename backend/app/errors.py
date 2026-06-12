"""Typed API error envelope (Constitution III / FR-009)."""
from __future__ import annotations


class ApiError(Exception):
    """Raise anywhere below a route; the global handler renders the envelope."""

    def __init__(self, status_code: int, code: str, message: str) -> None:
        super().__init__(message)
        self.status_code = status_code
        self.code = code
        self.message = message


def trip_not_found() -> ApiError:
    return ApiError(404, "trip_not_found", "Viagem não encontrada.")


def generation_unavailable() -> ApiError:
    return ApiError(
        503,
        "generation_unavailable",
        "Geração indisponível: nenhuma credencial Gemini configurada no servidor.",
    )


def generation_failed(detail: str) -> ApiError:
    return ApiError(
        502,
        "generation_failed",
        f"A geração do roteiro falhou. Tente novamente. ({detail})",
    )
