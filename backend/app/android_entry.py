"""Chaquopy entry point: one loopback-only Uvicorn server per Android process."""
from __future__ import annotations

import os
import socket
import threading
import time
from typing import Any

_lock = threading.RLock()
_server: Any = None
_server_thread: threading.Thread | None = None
_server_socket: socket.socket | None = None
_server_error: BaseException | None = None
_server_port: int | None = None


def start_server(files_dir: str, port: int = 0, local_token: str | None = None) -> int:
    global _server, _server_thread, _server_socket, _server_error, _server_port
    with _lock:
        if _server_thread and _server_thread.is_alive() and _server_port:
            return int(_server_port)
        if _server_thread and not _server_thread.is_alive():
            stop_server()

        os.makedirs(files_dir, exist_ok=True)
        os.environ["DAFTAR_DATABASE_PATH"] = os.path.join(files_dir, "daftar-man.sqlite3")
        os.environ["DAFTAR_PORT"] = str(port or 0)
        if local_token:
            os.environ["DAFTAR_LOCAL_TOKEN"] = local_token

        # Import after applying the Android-private path and token. Database.DB
        # captures the path when app.database is imported.
        import uvicorn
        from .main import app

        listener = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        listener.bind(("127.0.0.1", int(port)))
        listener.listen(128)
        bound_port = int(listener.getsockname()[1])

        config = uvicorn.Config(
            app,
            host="127.0.0.1",
            port=bound_port,
            log_level="error",
            access_log=False,
            loop="asyncio",
            lifespan="on",
        )
        server = uvicorn.Server(config)
        error_holder: list[BaseException] = []

        def run_server() -> None:
            try:
                server.run(sockets=[listener])
            except BaseException as exc:  # surfaced to Kotlin if startup fails
                error_holder.append(exc)

        thread = threading.Thread(target=run_server, name="DaftarMan-API", daemon=True)
        _server = server
        _server_thread = thread
        _server_socket = listener
        _server_error = None
        _server_port = bound_port
        thread.start()

        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            if server.started:
                return bound_port
            if error_holder:
                _server_error = error_holder[0]
                break
            if not thread.is_alive():
                break
            time.sleep(0.05)

        detail = repr(_server_error) if _server_error else "startup timeout"
        stop_server()
        raise RuntimeError(f"DaftarMan API did not become ready: {detail}")


def stop_server() -> None:
    global _server, _server_thread, _server_socket, _server_port
    with _lock:
        server = _server
        thread = _server_thread
        listener = _server_socket
        if server is not None:
            server.should_exit = True
        if thread and thread.is_alive():
            thread.join(timeout=8)
        if listener is not None:
            try:
                listener.close()
            except OSError:
                pass
        _server = None
        _server_thread = None
        _server_socket = None
        _server_port = None


def create_backup(files_dir: str, destination: str) -> str:
    """Create a validated backup from Android's private files directory."""
    from pathlib import Path
    from .backup import create_backup as _create_backup

    source = Path(files_dir) / "daftar-man.sqlite3"
    target = Path(destination)
    _create_backup(source, target)
    return str(target)


def restore_backup(files_dir: str, source: str, local_token: str | None = None) -> int:
    """Restore a validated backup, then restart the same loopback port."""
    from pathlib import Path
    from .backup import restore_backup as _restore_backup, validate_database_file

    source_path = Path(source)
    # Reject an invalid backup before interrupting the currently running API.
    validate_database_file(source_path)

    current_port = int(_server_port or 0)
    stop_server()
    target = Path(files_dir) / "daftar-man.sqlite3"
    try:
        _restore_backup(source_path, target)
    finally:
        # Keep the application usable even when restore validation/replacement fails.
        start_server(files_dir, current_port, local_token)
    return int(_server_port or current_port)
