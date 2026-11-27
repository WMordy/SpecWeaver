# SpecWeaver container image: the built CLI plus a pinned k6 binary, so a
# config and specs mounted at /work can run with a single `docker run`.
#
# Versions are declared once here (audit and bump in one place):
#   * NODE_IMAGE: Node base image, shared by the builder, the k6 fetch stage,
#     and the runtime. Pinned by tag; satisfies package.json "engines".
#   * K6_VERSION: official Grafana GitHub release tag (never "latest"). The
#     tarball's SHA-256 is verified against the release checksums file below.
ARG NODE_IMAGE=node:20-bookworm-slim
ARG K6_VERSION=v2.4.0

FROM ${NODE_IMAGE} AS builder
WORKDIR /app
# `--ignore-scripts` skips the package's `prepare` (tsc) before src/ exists;
# the build runs explicitly below.
COPY package.json package-lock.json ./
RUN npm ci --ignore-scripts --no-audit --no-fund
COPY tsconfig.json ./
COPY src ./src
RUN npm run build

# Download and checksum-verify the pinned k6 release.
FROM ${NODE_IMAGE} AS k6
ARG K6_VERSION
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends curl ca-certificates; \
    rm -rf /var/lib/apt/lists/*; \
    arch="$(dpkg --print-architecture)"; \
    case "${arch}" in amd64|arm64) ;; *) echo "unsupported architecture: ${arch}" >&2; exit 1 ;; esac; \
    tarball="k6-${K6_VERSION}-linux-${arch}.tar.gz"; \
    base="https://github.com/grafana/k6/releases/download/${K6_VERSION}"; \
    curl -fsSL --retry 3 --retry-delay 2 -o "/tmp/${tarball}" "${base}/${tarball}"; \
    curl -fsSL --retry 3 --retry-delay 2 -o /tmp/k6-checksums.txt "${base}/k6-${K6_VERSION}-checksums.txt"; \
    (cd /tmp && grep " ${tarball}\$" k6-checksums.txt | sha256sum -c -); \
    tar -xzf "/tmp/${tarball}" -C /tmp; \
    install -m 0755 "/tmp/k6-${K6_VERSION}-linux-${arch}/k6" /usr/local/bin/k6; \
    rm -rf /tmp/k6*

FROM ${NODE_IMAGE} AS runtime
ARG NODE_IMAGE
ARG K6_VERSION
LABEL org.opencontainers.image.title="specweaver" \
      org.opencontainers.image.description="Turn OpenAPI definitions plus a YAML config into k6 load tests." \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.base.name="${NODE_IMAGE}" \
      com.specweaver.k6.version="${K6_VERSION}"

ENV NODE_ENV=production

# SpecWeaver can fetch remote https specs, so trust roots must be present.
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates \
 && rm -rf /var/lib/apt/lists/*

COPY --from=k6 /usr/local/bin/k6 /usr/local/bin/k6

WORKDIR /app
COPY package.json package-lock.json ./
# Production dependencies only; `--ignore-scripts` keeps the dev-only `prepare`
# (tsc) from running in the runtime stage.
RUN npm ci --omit=dev --ignore-scripts --no-audit --no-fund \
 && npm cache clean --force \
 && rm -rf /root/.npm

COPY --from=builder /app/dist ./dist
RUN chmod 0755 /app/dist/cli.js \
 && ln -s /app/dist/cli.js /usr/local/bin/specweaver

# The image's `node` user is uid/gid 1000, matching the first human account on
# typical Linux hosts, so a `-v "$PWD/...:/work"` mount stays readable and
# writable (`--out results.json`) without extra flags.
RUN mkdir -p /work && chown node:node /work
WORKDIR /work
USER node

ENTRYPOINT ["specweaver"]
