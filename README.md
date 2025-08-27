# OpenMagnetics Monorepo (Root)

End‑to‑end dev setup with Docker Compose and Git submodules. Common tasks are wrapped in scripts under `scripts/`.

## Quick Start

- Clone: `git clone <ROOT_REPO_URL> openmagnetics && cd openmagnetics`
- Init submodules: `./scripts/bootstrap.sh`
- Start stack: `./scripts/up.sh`
- Stop stack: `./scripts/down.sh`

URLs
- Frontend: `http://localhost:5173`
- Backend API: `http://localhost:8000`
- RabbitMQ UI: `http://localhost:15672` (guest/guest)

## Scripts

- `scripts/bootstrap.sh`: Sync/init all submodules.
- `scripts/up.sh`: `docker compose up --build`.
- `scripts/down.sh`: `docker compose down` (pass `-v` to drop volumes).
- `scripts/rebuild_web.sh`: Rebuild `backend` and `frontend` images, then up.
- `scripts/wsl_install_build_tools.sh`: Install C++ build tools in Ubuntu WSL.
- `scripts/wsl_build_cpp.sh`: Build and test MAS and MKF in WSL.

## Notes

- VS Code: enable Git → Auto Repository Detection: `all`, and Detect Submodules.
- Some backend features require RabbitMQ/Celery and FreeCAD; FreeCAD is not included in the compose stack.
- For native C++ builds, use WSL scripts above; Docker compose is sufficient for web dev.

