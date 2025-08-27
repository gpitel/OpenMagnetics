# OpenMagnetics Monorepo (Root)

End‑to‑end dev setup with Docker Compose and Git submodules. Common tasks are wrapped in scripts under `scripts/`.

## Prerequisites

- Docker and Compose: install Docker Desktop (Windows/macOS) or Docker Engine + Compose plugin (Linux). Verify with `docker --version` and `docker compose version`.
- Windows users: enable and install WSL 2 and Ubuntu. See quick steps below.
- Hardware virtualization: ensure it’s enabled in BIOS/firmware.

### Windows + WSL 2 (recommended)

1) Install WSL + Ubuntu
   - Open PowerShell (Administrator) and run: `wsl --install -d Ubuntu`
   - Reboot if prompted. Ensure WSL 2 is default: `wsl --set-default-version 2`

2) Install Docker Desktop
   - Download from https://www.docker.com/products/docker-desktop/
   - In Settings → Resources → WSL Integration, enable integration for your Ubuntu distro.
   - Confirm Docker works inside WSL: `wsl -d Ubuntu` then `docker version` and `docker compose version`.

3) Optional: native C++ builds in WSL
   - Inside Ubuntu: `./scripts/wsl_install_build_tools.sh`
   - Build MAS/MKF: `./scripts/wsl_build_cpp.sh`

### macOS

- Install Docker Desktop for Mac and verify `docker` and `docker compose`.

### Linux

- Install Docker Engine and the Compose plugin via your distro’s package manager. Add your user to the `docker` group or use `sudo`.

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
- FreeCAD is installed in the backend image and available in the compose stack (headless via `QT_QPA_PLATFORM=offscreen`).
- For native C++ builds, use WSL scripts above; Docker compose is sufficient for web dev.

## Healthchecks

- Backend: verifies FreeCAD imports and FastAPI responds on `/`.
- Worker: verifies FreeCAD imports and broker/DB sockets (RabbitMQ, Postgres, Mongo).
- Frontend waits for backend health before starting.
