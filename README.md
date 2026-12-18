# nodejs-dcmtk

Docker image based on Node.js Alpine with DCMTK (DICOM Toolkit) pre-installed and compiled with full library support.

## Features

- **Node.js** on Alpine Linux (minimal footprint)
- **DCMTK** (DICOM Toolkit) compiled from source with:
  - ✅ XML support (libxml2)
  - ✅ zlib compression
  - ✅ PNG output support (libpng)
  - ✅ TIFF output support (libtiff)
  - ✅ JPEG codec support (IJG — encode/decode JPEG Baseline, Extended, Lossless)
  - ✅ JPEG-LS codec support (CharLS — encode/decode JPEG-LS Lossless & Near-Lossless)
  - ✅ RLE codec support (encode/decode RLE Lossless)
  - ✅ OpenSSL support (TLS for DICOM networking + `dcmsign` digital signatures)
  - ❌ JPEG 2000 — not available ([dcmjp2k](https://dicom.offis.de/en/dcmtk-expansion-modules/dcmjp2k/) is a commercial OFFIS expansion module, not part of the open-source DCMTK)
  - ❌ TCP Wrappers — not available on Alpine Linux
- Multiple DCMTK and Node.js version combinations available
- All DCMTK command-line tools pre-installed

## Supported Tags

Each DCMTK × Node.js combination is published under two tags:

| Tag pattern | Example | Updates |
|---|---|---|
| `dcmtk-{DCMTK_VERSION}-nodejs-{NODE_MAJOR}` | `dcmtk-3.7.0-nodejs-24` | Floating: moves to each new Node.js release in that major line (including security fixes) |
| `dcmtk-{DCMTK_VERSION}-nodejs-{NODE_VERSION}-alpine{ALPINE_VERSION}` | `dcmtk-3.7.0-nodejs-24.22.1-alpine3.24` | Pinned: never changes |

Use the floating tag to pick up Node.js security releases automatically, or the pinned tag for fully reproducible builds.

**DCMTK Versions:** 3.6.7, 3.6.8, 3.6.9, 3.7.0  
**Node.js Versions:** 22.x, 24.x, 26.x (Alpine 3.24)

### Alpine-Node variant

These tags start from `alpine:3.24` or `alpine:3.25` and install Node.js from Alpine's own packages instead of using the official `node` image. Node then uses Alpine's system OpenSSL rather than a bundled copy, so `apk upgrade` patches OpenSSL, and image scanners no longer report the official image's bundled OpenSSL headers or its Node binary.

| Tag pattern | Example | Updates |
|---|---|---|
| `dcmtk-{DCMTK_VERSION}-alpine{ALPINE_VERSION}-nodejs{NODE_MAJOR}` | `dcmtk-3.7.0-alpine3.24-nodejs24` | Floating: moves to each rebuild, with the Alpine `nodejs` package current at build time |
| `dcmtk-{DCMTK_VERSION}-alpine{ALPINE_VERSION}-nodejs{NODE_VERSION}` | `dcmtk-3.7.0-alpine3.24-nodejs24.22.3` | Fixed Node.js version; a rebuild at the same version still takes newer Alpine packages. Pin by digest for byte-for-byte reproducible builds |

Available for DCMTK 3.7.0:

| Alpine | Node.js | Alpine package |
|---|---|---|
| 3.24 | 24 | `nodejs` |
| 3.24 | 26 | `nodejs-current` (stuck at 26.13.1, affected by CVE-2026-143945: use 3.25) |
| 3.25 | 26 | `nodejs` |

How it differs from the official-image tags:

- **No npm, npx, yarn or corepack.** Their vendored dependency trees are a large share of image scan findings. Install dependencies in a builder stage (for example `FROM node:24-alpine`) and copy `node_modules` into this image. Native addons built there share the Node.js major's ABI and musl, but test any that link OpenSSL or zlib: Alpine's Node uses the system copies, not bundled ones.
- **Run `apk upgrade --no-cache` in your own image** to pick up Alpine fixes (OpenSSL included) published after this image was built.
- A `node` user and group exist at uid/gid 1000, as in the official image.

```dockerfile
FROM node:24-alpine AS deps
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev

FROM michaelleehobbs/nodejs-dcmtk:dcmtk-3.7.0-alpine3.24-nodejs24
RUN apk upgrade --no-cache
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
USER node
CMD ["node", "index.js"]
```

## Quick Start

```bash
# Pull the image
docker pull michaelleehobbs/nodejs-dcmtk:dcmtk-3.7.0-nodejs-24

# Run interactively
docker run -it --rm michaelleehobbs/nodejs-dcmtk:dcmtk-3.7.0-nodejs-24 sh

# Convert DICOM to PNG
docker run --rm -v $(pwd):/data michaelleehobbs/nodejs-dcmtk:dcmtk-3.7.0-nodejs-24 \
  dcm2pnm --write-png /data/input.dcm /data/output.png

# Convert DICOM to TIFF
docker run --rm -v $(pwd):/data michaelleehobbs/nodejs-dcmtk:dcmtk-3.7.0-nodejs-24 \
  dcm2pnm --write-tiff /data/input.dcm /data/output.tiff
```

## Available DCMTK Tools

All standard DCMTK command-line tools are available in `/usr/local/bin/`:

- **Conversion**: `dcm2json`, `dcm2pdf`, `dcm2pnm`, `dcm2xml`, `img2dcm`, `pdf2dcm`, `stl2dcm`, `xml2dcm`, `dcmj2pnm`*, `dcm2img`*
- **Compression**: `dcmcjpeg`, `dcmcjpls`, `dcmcrle`, `dcmdjpeg`, `dcmdjpls`, `dcmdrle`
- **Image Processing**: `dcmquant`, `dcmscale`, `dcmicmp`
- **Inspection**: `dcmdump`, `dcmftest`
- **Networking**: `dcmsend`, `dcmrecv`, `dcmqrscp`, `dcmqrti`
- **Print**: `dcmprscp`, `dcmprscu`, `dcmpsprt`
- And many more...

> **Note:** Tool availability varies by DCMTK version. For example, `dcmj2pnm` was replaced by `dcm2img` in version 3.6.9. Always refer to the [official DCMTK documentation](https://support.dcmtk.org/docs/) for version-specific tool information.

Run any tool with `--help` to see options:
```bash
docker run --rm michaelleehobbs/nodejs-dcmtk:dcmtk-3.7.0-nodejs-24 dcm2pnm --help
```

## PNG/TIFF Output Options

The `dcm2pnm` tool supports multiple output formats:

```bash
# 8-bit or 24-bit PNG
dcm2pnm --write-png input.dcm output.png

# 16-bit or 48-bit PNG
dcm2pnm --write-16-bit-png input.dcm output.png

# 8-bit or 24-bit TIFF
dcm2pnm --write-tiff input.dcm output.tiff
```

## Use Cases

### As a Base Image

```dockerfile
FROM michaelleehobbs/nodejs-dcmtk:dcmtk-3.7.0-nodejs-24

WORKDIR /app
COPY package*.json ./
RUN npm install
COPY . .

CMD ["node", "index.js"]
```

### In Node.js Applications

```javascript
const { exec } = require('child_process');
const util = require('util');
const execPromise = util.promisify(exec);

async function convertDicomToPng(inputPath, outputPath) {
  const { stdout, stderr } = await execPromise(
    `/usr/local/bin/dcm2pnm --write-png ${inputPath} ${outputPath}`
  );
  return stdout;
}
```

### With Docker Compose

```yaml
version: '3.8'
services:
  dicom-processor:
    image: michaelleehobbs/nodejs-dcmtk:dcmtk-3.7.0-nodejs-24
    volumes:
      - ./data:/data
      - ./app:/app
    working_dir: /app
    command: node process-dicom.js
```

## Environment Variables

- `DCMDICTPATH`: Pre-configured to `/usr/local/share/dcmtk/dicom.dic`

## Building From Source

```bash
git clone https://github.com/michaelleehobbs/nodejs-dcmtk
cd nodejs-dcmtk
docker build \
  --build-arg NODE_VER=24.22.1-alpine3.24 \
  --build-arg DCMTK_VER=3.7.0 \
  -t nodejs-dcmtk:custom .

# Alpine-Node variant: builder and runtime must be the same Alpine image
ALPINE_IMAGE=alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
docker build --target alpine-node \
  --build-arg BUILDER_IMAGE=$ALPINE_IMAGE \
  --build-arg ALPINE_IMAGE=$ALPINE_IMAGE \
  --build-arg NODE_APK=nodejs~24 \
  --build-arg DCMTK_VER=3.7.0 \
  -t nodejs-dcmtk:alpine-node24 .
```

## License

This image includes:
- **Node.js**: [MIT License](https://github.com/nodejs/node/blob/main/LICENSE)
- **DCMTK**: [BSD-style License](https://dicom.offis.de/dcmtk.php.en)
- **Alpine Linux**: Various open source licenses

## Links

- [DCMTK Official Documentation](https://support.dcmtk.org/)
- [DCMTK GitHub Repository](https://github.com/DCMTK/dcmtk)
- [Node.js Documentation](https://nodejs.org/docs/)
- [Docker Hub](https://hub.docker.com/r/michaelleehobbs/nodejs-dcmtk)
- [GitHub Repository](https://github.com/michaelleehobbs/nodejs-dcmtk)

## Contributing

Issues and pull requests welcome at [github.com/michaelleehobbs/nodejs-dcmtk](https://github.com/michaelleehobbs/nodejs-dcmtk)

