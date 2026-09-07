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

## This Machine — ENG-LEGION1

This setup was first built on ENG-SURFACE3 under Docker Desktop. It now runs on
ENG-LEGION1 (Ryzen 9 9955HX3D, 16C/32T, 63 GB) under **Rancher Desktop**, and four things
differ. Everything else in this README applies unchanged.

**Docker is Rancher Desktop with the moby engine.** `docker` and `docker compose` behave as
documented and Kubernetes is off. Start it before anything below; the containers then come
back on their own restart policies.

**Bind-mount paths depend on which shell you are in.** Rancher does no Windows→Linux path
translation:

| Shell | Path form | Note |
|---|---|---|
| PowerShell | `C:\Users\gpitel\...` | what `docker compose` derives from the relative mounts in `docker-compose.yml`; works |
| Git Bash | `/mnt/c/Users/gpitel/...` | also needs `MSYS_NO_PATHCONV=1`, or Git Bash rewrites `-w /app` into `C:/Program Files/Git/app` |

A Windows path passed from Git Bash mounts an **empty** directory and reports no error: the
container starts, the mount point exists, nothing is in it. Prefer `scripts/up_vite.sh` and
`scripts/up_upstream.sh` over retyping the `docker run` lines.

**The repos are cloned with `core.autocrlf=false`** while the global setting is `true`. That
is deliberate — the mismatch is what made WSL-side `git status` report ~75 phantom modified
files under `MKF/tests` where Windows git correctly reported 2. These repos are LF upstream;
clone new ones with `git -c core.autocrlf=false clone`.

**The WSL distro is Ubuntu 26.04, finished by hand.** `wsl --install Ubuntu` prints nothing
and exits 0 long before the distro appears — give it ~20 minutes before assuming it failed,
and don't race it with `wsl --import`, which then fails `ERROR_ALREADY_EXISTS`. It ships with
no user account; `gpitel` (uid 1000, passwordless sudo) and `/etc/wsl.conf` were added
after. Passwordless sudo is on purpose: on SURFACE3 sudo wanted a password, which is how
4172 root-owned files ended up in `MKF/build` where cmake could not rewrite its own cache.

Toolchain in the distro: gcc/g++ 15.2, cmake 4.2.3, ninja 1.13.2, python 3.14, node + npm,
and quicktype 26 on PATH. cmake 4 configures MKF with no policy overrides.

### The MKF build trees here

Two trees, both in WSL's own filesystem — sources stay on `/mnt/c`, but a build tree on 9p
is far slower and makes loadavg unreadable:

| Tree | Tests | For |
|---|---|---|
| `~/mkfclean` | OFF | the fast probe loop — `make -C ~/mkfclean MKF` |
| `~/mkftests` | ON | the only tree that can prove a behaviour change — `make -C ~/mkftests MKF_tests` |

Both configured with `-DCMAKE_BUILD_TYPE=Release -DMKF_USE_KIRCHHOFF=OFF
-DENABLE_NGSPICE=OFF -DMAS_DIRECTORY=$HOME/mkfgen/MAS -DCAS_DIRECTORY=$HOME/mkfgen/CAS`,
using the Makefile generator so `CMakeFiles/MKF.dir/flags.make` stays available for
single-file type-checks.

Measured here at `-j 12`, against the same steps `magneticdesigner/CLAUDE.md` timed on
ENG-SURFACE3. That file's cost table is now **conservative** for this machine, and the
header-edit case in particular is no longer the 23-minute wall it describes:

| Step | ENG-LEGION1 | SURFACE3 (per CLAUDE.md) |
|---|---|---|
| one `src/*.cpp` edit -> `make MKF` (library relinked) | **20 s** | 33 s + 12 s link |
| full MKF library from cold (`~/mkfclean`) | **2 min 52 s** | ~10 min |
| full `MKF_tests` from cold (`~/mkftests`) | **6 min 1 s** | 23 min |
| `MKF_tests "[multi-column]"` | 4 s, 986 assertions | 7 s |

`[multi-column]` gives **29/30, 985/986 assertions**. The one failure is the documented
pre-existing one, not yours: `WoundWith_WebFixtureMultiWindowBobbin` opens
`/home/alf/OpenMagnetics/WebFrontend/tests/fixtures/multicolumn_e42_transformer.json`, the
upstream maintainer's own path (`TestMultiColumnWindingWindows.cpp:714`,
`fixtureFile.is_open()` false). Expect 29/30 and read a 30/30 as suspicious.

**MAS.hpp no longer has to be generated on the Windows side.** `CMakeLists.txt` now calls
`npx -y quicktype@23.0.170` (pinned because quicktype ≥24 fails on the schema's `allOf`), and
node is installed in the distro, so cmake generates the header from the current schemas
itself. The old recipe — generate on Windows, copy in, `touch` it so make skips the command —
is obsolete, and so is `-DQUICKTYPE_EXECUTABLE=/bin/true`.

`CAS.hpp` is still a stub at `~/mkfgen/CAS/CAS.hpp`: `add_dependencies(MKF MAS CAS ...)` means
the target must produce a file, real CAS generation still dies on an unresolvable `$ref`, and
no MKF source includes the header.

## Quick Start

- Clone: `git clone <ROOT_REPO_URL> openmagnetics && cd openmagnetics`
- Init submodules: `./scripts/bootstrap.sh`
- Start stack: `./scripts/up.sh`
- Stop stack: `./scripts/down.sh`

URLs
- Frontend (Vite dev server, `om-dev-vite`): `http://localhost:5173`
- Frontend (Compose `frontend` service, usually not run): `http://localhost:4273`
- Backend API: `http://localhost:8001`
- RabbitMQ UI: `http://localhost:15772` (guest/guest)

## Container Inventory & Naming

Two **completely separate** OpenMagnetics installs can run side by side on this machine,
so container names are prefixed to keep them apart at a glance in `docker ps`:

- **`om-upstream`** — the prebuilt public build (`alfvii/openmagnetics:latest`): the whole
  openmagnetics.com stack in a single container. Reference only; contains none of your
  code. Auto-updated hourly by `watchtower-om-upstream`.
- **`om-dev-*`** — this repo's Compose stack, built from your forks. The Compose project
  is named `om-dev` (see `name:` at the top of `docker-compose.yml`), which is what
  produces the prefix.

| Container | What it is | Ports (host→container) |
|-----------|------------|------------------------|
| `om-upstream` | Prebuilt upstream reference build, standalone `docker run` | 4173 (UI), 8000 (API) |
| `om-dev-backend-1` | Compose `backend` — your FastAPI + FreeCAD + LaTeX | 8001→8000 |
| `om-dev-worker-1` | Compose `worker` — Celery, same image as backend, no published port | — |
| `om-dev-postgres-1` | Compose Postgres | 5532→5432 |
| `om-dev-mongo-1` | Compose Mongo | 27117→27017 |
| `om-dev-rabbitmq-1` | Compose RabbitMQ | 5772 (broker), 15772 (UI) |
| `om-dev-vite` | Hand-run `node:22` Vite dev server — **the frontend normally developed against**; mounts `WebFrontend`, `WebSharedComponents`, `MagneticBuilderApp` | 5173→5173 |
| `watchtower-om-upstream` | Watchtower scoped to `om-upstream` only (hourly, `--cleanup`) | — |

Two things that surprise people:

1. **`om-dev-vite` is not a Compose service.** It's launched by hand and stands in for the
   Compose `frontend` service, which is usually left down. If you *do* start the Compose
   frontend it serves :4273, not :5173 — so both can run at once without colliding.
2. **`om-upstream` owns host port 8000**, which is why the Compose backend publishes
   **8001** and the other services use offset ports (5532/27117/5772/15772). Nothing needs
   stopping to run both.

Renaming rules if you ever change this: `watchtower-om-upstream` takes its target as a
command argument (`--cleanup om-upstream`), so renaming the upstream container means
**recreating** watchtower, not just `docker rename`. And renaming the Compose project
changes the volume prefix too — migrate `om-dev_pgdata` / `om-dev_mongodata` or the stack
comes up with empty databases.

### Recreating the hand-run containers

Neither of these comes from a Compose file. `scripts/up_vite.sh` and
`scripts/up_upstream.sh` run them with the path forms that work on this machine
(see *This Machine* above); the equivalent commands are below for reference.

`om-dev-vite` — the Vite dev server. Note the mount layout: `WebSharedComponents` and
`MagneticBuilderApp` go **inside** `/app` (not at the filesystem root as the Compose
`frontend` service does), because Vite must resolve them through `WebFrontend`'s own
`node_modules`:

```bash
docker run -d --name om-dev-vite \
  -w /app \
  -e CHOKIDAR_USEPOLLING=true \
  -p 5173:5173 \
  -v /mnt/c/Users/gpitel/workspace/openmagnetics/WebFrontend:/app \
  -v /mnt/c/Users/gpitel/workspace/openmagnetics/WebSharedComponents:/app/WebSharedComponents \
  -v /mnt/c/Users/gpitel/workspace/openmagnetics/MagneticBuilderApp:/app/MagneticBuilder \
  node:22-bookworm-slim sh -lc 'npm run dev -- --host --port 5173'
```

`om-upstream` — the prebuilt public build (`USE_CELERY=False` runs it single-container):

```bash
docker run -d --name om-upstream --restart unless-stopped \
  -p 4173:4173 -p 8000:8000 \
  -e USE_CELERY=False \
  alfvii/openmagnetics:latest
```

`watchtower-om-upstream` — auto-updates `om-upstream` hourly, nothing else. The
`DOCKER_API_VERSION` line is required on this machine: containrrr/watchtower 1.7.1 is
abandoned and announces Docker API 1.25, which docker 29.x refuses, so without it the
container crash-loops once a minute and never checks for an update:

```bash
docker run -d --name watchtower-om-upstream --restart unless-stopped \
  -e DOCKER_API_VERSION=1.41 \
  -v /var/run/docker.sock:/var/run/docker.sock \
  containrrr/watchtower --interval 3600 --cleanup om-upstream
```

## How the Docker Stack Works

`docker compose` brings up **six services**: a Vue frontend, a FastAPI backend, a Celery
worker, and three backing stores (Postgres, Mongo, RabbitMQ). The `backend` and `worker`
share one image; `frontend` and `backend` are built locally from their module
Dockerfiles, the rest are stock images.

| Service | Image | Role | Ports (host→container) |
|---------|-------|------|------------------------|
| `frontend` | built from `WebFrontend/Dockerfile` (node:20) | Vue 3 + Vite dev server; proxies API calls to `backend`. Usually left down in favour of `om-dev-vite` | 4273→5173 |
| `backend` | built from `WebBackend/Dockerfile` (python:3.10 + FreeCAD/LaTeX/gnuplot) | FastAPI API (`api.py`); enqueues long jobs as Celery tasks | 8001→8000 |
| `worker` | same image as `backend` | Celery worker — runs the queued jobs (`app.backend.plotter`) | — |
| `rabbitmq` | `rabbitmq:3.13-management` | Celery message broker | 5772→5672 (broker), 15772→15672 (UI, guest/guest) |
| `postgres` | `postgres:15` | Relational store (db/user/pass: `openmagnetics`) | 5532→5432 |
| `mongo` | `mongo:6` | Document store (root user/pass: `openmagnetics`) | 27117→27017 |

### How requests flow

1. The browser hits the **frontend** (:5173 for `om-dev-vite`, :4273 for the Compose
   `frontend` service); Vite proxies API calls to `backend:8000` (`VITE_BACKEND_PROXY`).
2. The **backend** (FastAPI) serves the API. Heavy/async work — plots, FreeCAD 3D
   geometry, renders — is pushed onto **RabbitMQ** as a Celery task instead of blocking
   the request.
3. The **worker** consumes those tasks from RabbitMQ, runs them (it has FreeCAD too), and
   returns results via the RPC result backend.
4. **Postgres** and **Mongo** hold persistent data; `cci_coords` is mounted into the
   backend as reference data.

Services reach each other by Compose service name (`backend:8000`, `rabbitmq:5672`,
`postgres:5432`, `mongo:27017`) on the default Compose network — those are *container*
ports and are unaffected by the offset host ports above.

### Starting and stopping

> No need to stop `om-upstream` first. Every Compose host port is offset specifically so
> the two stacks coexist: the prebuilt container keeps 4173/8000, this stack uses
> 8001/5532/27117/5772/15772.

```bash
# from the repo root (C:\Users\gpitel\workspace\openmagnetics)

# Start everything (builds images on first run). Scripts are bash → run in WSL/Git Bash:
./scripts/up.sh                 # = docker compose up --build  (foreground, streams logs)
# …or run the compose command directly (works in PowerShell too):
docker compose up --build       # add -d to run detached (in the background)

docker compose ps               # see service status / health
docker compose logs -f backend  # tail one service's logs (Ctrl-C to detach)

./scripts/down.sh               # = docker compose down  (stop + remove containers)
docker compose down -v          # also DROP the db volumes (wipes Postgres/Mongo data)
```

Startup order is automatic: the three backing stores come up and pass their healthchecks
first, then `backend` starts and becomes healthy, then `frontend`. The **first**
`--build` is slow because the backend image installs FreeCAD and LaTeX.

Other useful commands:

```bash
docker compose up -d postgres mongo rabbitmq   # bring up only the infra (e.g. to run the API on the host)
docker compose restart backend worker          # reload backend after Python edits (no --reload in-container)
./scripts/rebuild_web.sh                        # rebuild backend+frontend images, then up (after dep/Dockerfile changes)
```

### Volumes & data

- `pgdata`, `mongodata` — named volumes that **persist** Postgres/Mongo data across
  restarts; removed only by `docker compose down -v`.
- `frontend_node_modules` — a named volume for the frontend's `node_modules`, so the
  host folder doesn't shadow the deps installed inside the image.
- Source folders and `cci_coords` are **bind-mounted** (see *Developing* below).

## Scripts

- `scripts/bootstrap.sh`: Sync/init all submodules.
- `scripts/up.sh`: `docker compose up --build`.
- `scripts/down.sh`: `docker compose down` (pass `-v` to drop volumes).
- `scripts/rebuild_web.sh`: Rebuild `backend` and `frontend` images, then up.
- `scripts/wsl_install_build_tools.sh`: Install C++ build tools in Ubuntu WSL.
- `scripts/wsl_build_cpp.sh`: Build and test MAS and MKF in WSL. Superseded on this
  machine by the two configured trees under *The MKF build trees here* -- it builds
  in-tree on `/mnt/c`, which is slower and leaves artifacts in the checkout.
- `scripts/up_vite.sh`: Start `om-dev-vite` (the frontend at :5173) with the mount and
  path forms that work under Rancher Desktop.
- `scripts/up_upstream.sh`: Start `om-upstream` and its scoped watchtower (:4173/:8000).
- `scripts/sync_forks.sh`: Fetch + fast-forward every fork from its upstream. Never
  discards local commits; skips anything that cannot fast-forward. `--check` reports only.
- `scripts/deploy_libmkf_wasm.sh`: Install a freshly built `libMKF.wasm` into the dev
  frontend, gated on the embind name count so a stripped build cannot land silently.
  Needs an emsdk build tree at `~/wlm-build`, which is **not** set up on this machine.

## Developing — How to Change Each Module

This root ties together several **independent Git repositories** checked out side by
side. Each module has your fork as `origin` and the canonical OpenMagnetics repo as
`upstream`; you change a module in its own folder and ship it as a PR to that module's
repo. A change spanning several modules is one branch + PR **per module** (merge in
dependency order, e.g. `MKF` → `PyMKF` → `WebBackend`).

There are two kinds of module, with very different dev loops:

- **Web tier — edited live.** `WebFrontend`, `WebBackend`, the shared UI, and
  `cci_coords` are **bind-mounted** into the Compose containers (`./WebFrontend → /app`,
  `./WebBackend → /app`). The files Docker runs are the same files Git tracks — edit on
  the host and the container sees it.
- **Engine & libraries — built as packages.** `PyMKF`, `MVB`, and the C++ libs
  (`MAS`, `MKF`, `MKFNet`) are **not** mounted into the stack; the web tier consumes
  them as installed packages, so changes there need a rebuild + reinstall to show up in
  the running stack.

### Edit-and-test loop per module

| Module | Stack | Edit → how it takes effect | Test / run |
|--------|-------|----------------------------|------------|
| `WebFrontend` | Vue 3 + Vite | **Hot reload** at :5173 via `om-dev-vite` (`CHOKIDAR_USEPOLLING=true` enables watching over the mount). After a branch switch: `docker restart om-dev-vite` | `npm run dev`; E2E `npx cypress run` |
| `WebSharedComponents`, `MagneticBuilderApp` | Vue UI | Bind-mounted into `om-dev-vite` → edit on host, frontend hot-reloads | consumed by `WebFrontend` |
| `WebBackend` | FastAPI (`api.py`) + Celery `worker` | Live mount, but `uvicorn` has no `--reload` → **`docker compose restart backend worker`** | `pytest`; `uvicorn api:app --reload --port 8000` |
| `cci_coords` | Data files | Mounted at `/opt/openmagnetics/cci_coords` → restart backend | — |
| `PyMKF` | C++ binding (pybind11 / scikit-build) | **Compiled** — rebuild, reinstall into backend, restart | `cd PyMKF && pip install . && python test.py` |
| `MVB` | Python package | Standalone; backend pulls it from PyPI, so reinstall into backend to exercise local edits there | `cd MVB && pip install -e . && pytest` |
| `MAS`, `MKF`, `MKFNet` | C++ (CMake) | **Recompile** (feeds `PyMKF`). Native build in WSL: `./scripts/wsl_build_cpp.sh` | `cmake -S . -B build && cmake --build build -j && ctest --test-dir build` |

`Lab` is a standalone/experimental repo and is not part of the Compose stack.

### The C++ → stack path (the slow loop)

`WebBackend` does `import PyMKF`, and `PyMKF` is a compiled wheel built on top of the C++
libraries (`MKF`, `MAS`). A C++ engine change only reaches the API after you:

1. build/test the C++ lib — `./scripts/wsl_build_cpp.sh` (CMake + Ninja + `ctest`), then
2. rebuild the binding — `cd PyMKF && pip install .`, and
3. reinstall `PyMKF` into the backend (rebuild the image, or `pip install .` inside the
   container) and `docker compose restart backend worker`.

Pure frontend or pure backend changes avoid all of this — frontend is instant, backend
is one `restart`.

### Git workflow (per repo)

Both remotes are already configured in every module:

- `origin`   → your fork — push here
- `upstream` → `OpenMagnetics/<Module>` — sync from here, PR target

```bash
cd WebBackend                               # the module you're changing
git switch -c feat/short-description         # branch off main — don't commit on main
# …edit, restart/rebuild as above, test…
git commit -am "WebBackend: <what changed>"
git push -u origin feat/short-description
gh pr create --repo OpenMagnetics/WebBackend --base main   # PR to upstream
#   …or --repo <your-fork>/WebBackend to keep it on your fork
```

Stay current per repo with `git fetch upstream && git merge upstream/main`.

### Before you start

- Free the ports first — Compose frontend (4273), backend (8001), RabbitMQ UI (15772),
  Postgres (5532), Mongo (27117), plus 5173 for `om-dev-vite`. These deliberately avoid
  4173/8000, which `om-upstream` holds, so both stacks can run together.
- Branch each module before editing so its `main` stays clean.

## Notes

- VS Code: enable Git → Auto Repository Detection: `all`, and Detect Submodules.
- FreeCAD is installed in the backend image and available in the compose stack (headless via `QT_QPA_PLATFORM=offscreen`).
- For native C++ builds, use WSL scripts above; Docker compose is sufficient for web dev.

## Healthchecks

- Backend: verifies FreeCAD imports and FastAPI responds on `/`.
- Worker: verifies FreeCAD imports and broker/DB sockets (RabbitMQ, Postgres, Mongo).
- Frontend waits for backend health before starting.
