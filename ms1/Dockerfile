# ResumeProof MS1 — API gateway / orchestrator (Express + Prisma + BullMQ)
FROM node:20-slim AS build
WORKDIR /app
RUN apt-get update && apt-get install -y --no-install-recommends openssl && rm -rf /var/lib/apt/lists/*

# prisma/ must be present before install: postinstall runs `prisma generate`
COPY package.json package-lock.json ./
COPY prisma ./prisma
RUN npm ci

COPY tsconfig.json ./
COPY src ./src
RUN npm run build

FROM node:20-slim AS runtime
WORKDIR /app
# tini = minimal init: node as PID 1 ignores SIGTERM (server.ts has no handler),
# so without it `docker stop` / pod termination waits the full grace period then SIGKILLs.
# apt-get upgrade pulls Debian security fixes. The package managers bundled
# with the base image (npm, npx, yarn, corepack) aren't needed at runtime, so
# they're removed to shrink the attack surface; npm's bundled `tar` was a
# CRITICAL finding in the Trivy gate.
RUN apt-get update && apt-get upgrade -y \
 && apt-get install -y --no-install-recommends openssl tini \
 && rm -rf /var/lib/apt/lists/* \
 && rm -rf /usr/local/lib/node_modules /opt/yarn-* \
      /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack /usr/local/bin/yarn /usr/local/bin/yarnpkg
ENV NODE_ENV=production \
    MS1_PORT=7002

# node_modules keeps the Prisma CLI so migrations can run on startup
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY --from=build /app/prisma ./prisma
# seed helpers: `node scripts/seedAdmin.js` (needs ADMIN_EMAIL / ADMIN_PASSWORD)
COPY scripts ./scripts
COPY package.json ./

USER node
EXPOSE 7002
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD node -e "fetch('http://localhost:'+process.env.MS1_PORT+'/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

# Apply pending migrations, then start the API.
# tini forwards SIGTERM; `exec` replaces the shell so node is the signal target.
ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["sh", "-c", "node_modules/.bin/prisma migrate deploy && exec node dist/server.js"]
