# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Docker image project that combines Node.js Alpine with DCMTK (DICOM Toolkit) pre-compiled. Builds and publishes multi-version images to Docker Hub as `michaelleehobbs/nodejs-dcmtk:dcmtk-{VERSION}-nodejs-{VERSION}` (exact, e.g. `dcmtk-3.7.0-nodejs-24.22.1-alpine3.24`) and `dcmtk-{VERSION}-nodejs-{NODE_MAJOR}` (floating, e.g. `dcmtk-3.7.0-nodejs-24`). An Alpine-Node variant (Node from Alpine's `nodejs`/`nodejs-current` packages, system OpenSSL) publishes `dcmtk-{VERSION}-alpine{ALPINE}-nodejs{NODE_MAJOR}` (e.g. `dcmtk-3.7.0-alpine3.24-nodejs24`) and `...-nodejs{NODE_VERSION}`.

## Build & Test Commands

```bash
#   npm run build is stale: do not run it (see Workflow Generator below)
npm run test:build         # Build test image: Node 18.19.1 + DCMTK 3.6.7
npm run test:build2        # Build test image: Node 22.4.0 + DCMTK 3.6.8
npm run start:image:sleep  # Run test container for interactive debugging

# Manual local build
docker build --build-arg NODE_VER=24.12.0-alpine3.23 --build-arg DCMTK_VER=3.7.0 -t nodejs-dcmtk:test .

# Windows local build/test scripts
tools/localBuild.bat
tools/localTest.bat
```

## Architecture

### Dockerfile (multi-stage build)

**Builder stage** (Alpine 3.18): Installs dev tools (g++, make, cmake), clones DCMTK from GitHub, compiles with XML/zlib/PNG/TIFF support enabled, collects artifacts into `/out`.

**Final stage** (Node.js Alpine): Copies compiled DCMTK binaries from builder, installs only runtime libs (libxml2, zlib, libpng, tiff), sets `DCMDICTPATH=/usr/local/share/dcmtk/dicom.dic`.

Build args: `NODE_VER` (e.g. `24.12.0-alpine3.23`), `DCMTK_VER` (e.g. `3.7.0`), `BUILDER_IMAGE` (default `alpine:3.18`).

**alpine-node target** (`--target alpine-node`): digest-pinned `alpine` + `apk upgrade` + `apk add $NODE_APK` (`nodejs~24` or `nodejs-current~26` on 3.24, `nodejs~26` on 3.25), runtime libs, `node` user at 1000:1000, no npm/yarn/corepack. Needs `BUILDER_IMAGE` set to the same image as `ALPINE_IMAGE`; an `ldd` check fails the build on missing libraries or symbols, but it can't catch every mismatch. Each workflow matrix entry carries its own `alpine_image` digest; bump it there and the Dockerfile's `ALPINE_IMAGE` default.

### Workflow Generator (`src/`)

`src/index.js` uses Handlebars to generate a workflow from `src/workflow.template`, but its version lists and template are long out of date: running `npm run build` would overwrite the real workflow. Edit `.github/workflows/dockerimage.yml` directly.

### CI/CD

GitHub Actions triggers on every push. The `build` job's matrix builds all DCMTK × Node.js version combinations; `build-alpine-node` builds the Alpine-Node variant and smoke-tests it (node major, `openssl version`, the DCMTK tools consumers call) before pushing. Both build in parallel on `ubuntu-22.04` using `docker/build-push-action@v4` with BuildKit. Images are pushed to Docker Hub only on pushes to `main`/`master`; other branches build without publishing. The `DOCKER_USERNAME` and `DOCKER_PASSWORD` secrets live in the `dockerhub` GitHub environment, which only `main`/`master` can deploy from. `master` is protected by a ruleset requiring a PR and the `ci-success` check (an aggregate job that passes only if every matrix build succeeds).

## Current Version Matrix

- **DCMTK:** 3.6.7, 3.6.8, 3.6.9, 3.7.0
- **Node.js:** 22.23.4, 24.22.1, 26.15.1 (all Alpine 3.24)
- **Alpine-Node variant:** DCMTK 3.7.0 × Alpine 3.24 `nodejs` 24, Alpine 3.24 `nodejs-current` 26 (stuck at 26.13.1), Alpine 3.25 `nodejs` 26

To add versions: edit the matrices in `.github/workflows/dockerimage.yml`.

## Commit Style

Conventional commits: `feat:`, `fix:`, `docs:`, etc.
