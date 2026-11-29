# ResumeProof Docs Portal: marketing site + client dashboard (Next.js 15)
FROM node:20-slim AS build
WORKDIR /app

# NEXT_PUBLIC_* values are inlined into the browser bundle at build time,
# so the browser-reachable MS1 URL must be passed as a build argument.
ARG NEXT_PUBLIC_API_URL=http://localhost:7002
ENV NEXT_PUBLIC_API_URL=${NEXT_PUBLIC_API_URL} \
    NEXT_TELEMETRY_DISABLED=1

COPY package.json package-lock.json ./
RUN npm ci
COPY . .
# output: 'standalone' (next.config.mjs) traces the minimal server bundle
RUN npm run build

FROM node:20-slim AS runtime
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    PORT=3000 \
    HOSTNAME=0.0.0.0

# Debian security fixes, and no package managers at runtime (smaller attack surface)
RUN apt-get update && apt-get upgrade -y \
 && rm -rf /var/lib/apt/lists/* \
 && rm -rf /usr/local/lib/node_modules /opt/yarn-* \
      /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack /usr/local/bin/yarn /usr/local/bin/yarnpkg

# Standalone server + static assets only (no full node_modules tree)
COPY --from=build --chown=node:node /app/.next/standalone ./
COPY --from=build --chown=node:node /app/.next/static ./.next/static

USER node
EXPOSE 3000
CMD ["node", "server.js"]
