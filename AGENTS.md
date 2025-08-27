# Repository Guidelines

## Project Structure & Module Organization
- Monorepo layout with focused modules:
  - `WebFrontend/`: Vue 3 + Vite app; E2E tests in `cypress/`.
  - `WebBackend/`: FastAPI service (entry: `api.py`), Celery tasks under `app/backend/`.
  - `PyMKF/`: Python wrapper over C++ (scikit-build/pybind11).
  - `MVB/`: Python package `OpenMagneticsVirtualBuilder` with `src/` and `tests/`.
  - `MAS/`, `MKF/`, `MKFNet/`: C++ libraries built with CMake; each has docs/tests.
  - `WebSharedComponents/`: Shared UI components and assets for the frontend.

## Build, Test, and Development Commands
- Frontend:
  - `cd WebFrontend && npm ci && npm run dev` (start dev server).
  - `npm run build && npm run preview` (production build + preview).
  - `npx cypress open` or `npx cypress run` (E2E tests).
- Backend:
  - `cd WebBackend && python -m venv .venv && source .venv/bin/activate` (Windows: `.venv\Scripts\activate`).
  - `pip install -r requirements.txt && uvicorn api:app --reload --port 8000` (serve API).
  - Celery worker: `python -m celery -A plotter worker --loglevel=INFO`.
  - Prereqs for full features: FreeCAD, LaTeX, RabbitMQ (see `WebBackend/BUILD.md`).
- Python libs:
  - `cd MVB && pip install -e . && pytest`.
  - `cd PyMKF && pip install . && python test.py`.
- C++ libs (example):
  - `cd MAS && cmake -S . -B build && cmake --build build -j && ctest --test-dir build`.

## .github Tooling
- Docker: `.github/Dockerfile` provides a CI/dev image with FreeCAD, Node, and build tools; backend/worker containers in compose use this base.
- Compose: `.github/docker-compose.yml` runs RabbitMQ, backend, Celery worker, frontend, Postgres, and Mongo with bind mounts.
  - Start: `docker compose -f .github/docker-compose.yml up --build`.
  - URLs: frontend `http://localhost:5173`, backend `http://localhost:8000`, RabbitMQ UI `http://localhost:15672`.

## Coding Style & Naming Conventions
- Python: PEP 8, 4-space indent; module/file names `snake_case`; keep tests in `tests/`.
- C++: follow repo `.clang-format` (run `clang-format` on changes).
- Vue/JS: 2-space indent; component names `PascalCase`, files `kebab-case`.

## Testing Guidelines
- Python: prefer `pytest`; name files `test_*.py`; keep unit tests close to code.
- Frontend: Cypress in `WebFrontend/cypress`; mock backend or run local API.
- C++: add tests under `tests/` and run via `ctest`.

## Commit & Pull Request Guidelines
- Commits: imperative mood, scoped by module prefix, e.g., `WebBackend: add endpoint`, `MVB: fix builder`.
- PRs: clear summary, linked issues, repro/verification steps; include screenshots for UI; ensure builds/tests pass for touched modules.

## Security & Configuration Tips
- Backend CORS allows `http://localhost:5173` for local dev; adjust only if necessary.
- Some endpoints require RabbitMQ/Celery and FreeCAD; without them, related features are limited.
