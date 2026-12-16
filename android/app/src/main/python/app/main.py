from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.encoders import jsonable_encoder
import os

from .config import API_PREFIX, APP_NAME, APP_VERSION
from .database import close_database, initialise_database
from .responses import failure
from .routers import activities, cheques, dashboard, health, migration, people, records


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.db_ready = False
    await initialise_database()
    app.state.db_ready = True
    try:
        yield
    finally:
        app.state.db_ready = False
        await close_database()


app = FastAPI(title=APP_NAME, version=APP_VERSION, lifespan=lifespan)
# The API only binds to loopback. CORS is restricted to local development and
# packaged WebView origins; no credentialed cross-origin requests are enabled.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://127.0.0.1:5173", "http://localhost:5173", "null"],
    allow_origin_regex=r"https?://(127\.0\.0\.1|localhost)(:\d+)?",
    allow_credentials=False,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Content-Type", "Authorization", "X-Daftar-Local-Token"],
)


@app.exception_handler(HTTPException)
async def http_error_handler(_: Request, exc: HTTPException):
    message = str(exc.detail) if isinstance(exc.detail, str) else "درخواست قابل انجام نیست."
    return JSONResponse(status_code=exc.status_code, content=failure(message, exc.detail if isinstance(exc.detail, dict) else {}), headers=exc.headers)


@app.exception_handler(RequestValidationError)
async def validation_error_handler(_: Request, exc: RequestValidationError):
    return JSONResponse(status_code=422, content=jsonable_encoder(failure("اطلاعات واردشده معتبر نیست.", exc.errors())))


@app.exception_handler(Exception)
async def unhandled_error_handler(_: Request, exc: Exception):
    # Keep exception details out of the API response. Development logs can be
    # enabled explicitly by the local launcher.
    return JSONResponse(status_code=500, content=failure("خطای داخلی رخ داد. لطفاً دوباره تلاش کنید."))


@app.middleware("http")
async def local_token_guard(request: Request, call_next):
    expected = os.getenv("DAFTAR_LOCAL_TOKEN", "")
    if expected and request.url.path.startswith(API_PREFIX) and request.method != "OPTIONS":
        supplied = request.headers.get("authorization", "")
        if supplied != f"Bearer {expected}":
            return JSONResponse(status_code=401, content=failure("دسترسی محلی معتبر نیست."))
    return await call_next(request)


for route in (health, dashboard, people, records, cheques, activities, migration):
    app.include_router(route.router, prefix=API_PREFIX)


@app.get("/")
async def root():
    return {"app": APP_NAME, "version": APP_VERSION, "docs": f"{API_PREFIX}/docs"}
