from fastapi import FastAPI, HTTPException, Request, status
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.core.config import get_settings
from app.routers import anthropometric, auth, dashboard, fitness, performance


def create_app() -> FastAPI:
    """Creates and configures the AthletiQ FastAPI application."""
    settings = get_settings()

    application = FastAPI(
        title=settings.app_title,
        description=settings.app_description,
        version=settings.app_version,
    )

    application.add_middleware(
        CORSMiddleware,
        allow_origins=list(settings.cors_origins),
        allow_credentials=False,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @application.exception_handler(RequestValidationError)
    async def validation_exception_handler(
        _request: Request,
        exc: RequestValidationError,
    ) -> JSONResponse:
        errors = exc.errors()
        message = "Invalid registration information"
        if errors:
            first_error = errors[0]
            msg = str(first_error.get("msg", "")).strip()
            if msg.startswith("Value error, "):
                msg = msg[len("Value error, ") :]
            if msg:
                message = msg
        return JSONResponse(
            status_code=status.HTTP_400_BAD_REQUEST,
            content={"success": False, "message": message},
        )

    @application.exception_handler(HTTPException)
    async def http_exception_handler(
        _request: Request,
        exc: HTTPException,
    ) -> JSONResponse:
        detail = exc.detail if isinstance(exc.detail, str) else "Request failed"
        return JSONResponse(
            status_code=exc.status_code,
            content={"success": False, "message": detail},
        )

    @application.exception_handler(Exception)
    async def unhandled_exception_handler(
        _request: Request,
        _exc: Exception,
    ) -> JSONResponse:
        return JSONResponse(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            content={
                "success": False,
                "message": "Internal server error",
            },
        )

    application.include_router(auth.router)
    application.include_router(anthropometric.router)
    application.include_router(fitness.router)
    application.include_router(performance.router)
    application.include_router(dashboard.router)

    @application.get("/")
    def read_root():
        """Return a welcome message confirming the API is running."""
        return {
            "message": "Welcome to AthletiQ Backend!",
            "status": "Running successfully",
        }

    @application.get("/health")
    def health_check():
        """Return the health status of the backend service."""
        return {"status": "healthy"}

    return application


app = create_app()
