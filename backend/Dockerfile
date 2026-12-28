# syntax=docker/dockerfile:1
FROM node:22-bookworm-slim AS base
WORKDIR /app
ENV NPM_CONFIG_UPDATE_NOTIFIER=false

# Everything, including the compiler and the Prisma command line.
FROM base AS build
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY prisma ./prisma
COPY prisma.config.ts tsconfig.json tsconfig.build.json ./
COPY src ./src
RUN npm run build

# Applies database migrations, then exits. Kept out of the running API.
FROM build AS migrate
USER node
CMD ["node_modules/.bin/prisma", "migrate", "deploy"]

FROM base AS production-modules
COPY package.json package-lock.json ./
# npm also installs the Prisma command line here, as an optional peer of the client.
# The API never uses it, so it and what only it needs are left out of the image.
RUN npm ci --omit=dev --no-audit --no-fund \
  && cd node_modules \
  && rm -rf prisma typescript mysql2 @prisma/engines @prisma/fetch-engine @prisma/get-platform \
       @prisma/studio-core @prisma/dev @prisma/config \
  && npm cache clean --force

FROM base AS api
ENV NODE_ENV=production
COPY --from=production-modules /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY package.json ./
# A new volume copies this owner, so the unprivileged user can write to it.
RUN mkdir -p /data/uploads && chown -R node:node /data
USER node
EXPOSE 4000
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:4000/health').then(r=>process.exit(r.ok?0:1),()=>process.exit(1))"]
CMD ["node", "--enable-source-maps", "dist/server.js"]
