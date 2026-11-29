# ResumeProof Docs Portal — marketing site + client dashboard (Next.js 14)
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
RUN npm run build && npm prune --omit=dev

FROM node:20-slim AS runtime
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1

COPY --from=build /app/package.json ./
COPY --from=build /app/next.config.mjs ./
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/.next ./.next

USER node
EXPOSE 3000
CMD ["node_modules/.bin/next", "start", "-p", "3000"]
