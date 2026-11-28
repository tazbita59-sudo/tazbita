# Container image for the Tazbeta API (NestJS/Express).
# Runs anywhere that executes a container: Google Cloud Run (same Google Cloud
# project as the Firebase Hosting site), Render, Railway, Fly, a VPS...
#
# IMPORTANT: the API keeps its data in memory (StoreService) and resets on
# restart, so it must run as a single, always-on instance — not autoscaled to
# zero and not load-balanced across several replicas.

# ---- build ----
FROM node:20-alpine AS build
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

COPY tsconfig.json tsconfig.build.json ./
COPY src ./src
RUN npm run build

# ---- runtime ----
FROM node:20-alpine
WORKDIR /app
ENV NODE_ENV=production
ENV PORT=8080

COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

COPY --from=build /app/dist ./dist

EXPOSE 8080
CMD ["node", "dist/main.js"]
