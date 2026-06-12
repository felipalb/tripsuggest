"""TripSuggest API — FastAPI app factory."""
from __future__ import annotations

import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import get_settings
from app.errors import ApiError
from app.routes import itineraries, trips

logging.basicConfig(level=get_settings().log_level)


@asynccontextmanager
async def lifespan(app: FastAPI):
    if get_settings().auto_create_tables:
        from app.db.engine import init_models

        await init_models()
    yield


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(title="TripSuggest API", version="0.1.0", lifespan=lifespan)

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins_list or ["*"],
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.exception_handler(ApiError)
    async def api_error_handler(_: Request, exc: ApiError) -> JSONResponse:
        return JSONResponse(
            status_code=exc.status_code,
            content={"code": exc.code, "message": exc.message},
        )

    @app.exception_handler(RequestValidationError)
    async def validation_handler(
        _: Request, exc: RequestValidationError
    ) -> JSONResponse:
        return JSONResponse(
            status_code=400,
            content={"code": "validation_error", "message": str(exc.errors()[:3])},
        )

    # NOTE: Google Frontend intercepts /healthz on *.run.app and answers 404
    # before the container — keep /api/v1/health as the externally reachable one.
    @app.get("/healthz", tags=["meta"], include_in_schema=False)
    @app.get("/api/v1/health", tags=["meta"])
    async def healthz() -> dict:
        return {"status": "ok"}

    app.include_router(itineraries.router)
    app.include_router(trips.router)
    return app


app = create_app()
