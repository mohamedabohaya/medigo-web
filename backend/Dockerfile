# Multi-stage build so the final image only carries production
# dependencies and the compiled output, not the whole TypeScript toolchain.
FROM node:20-slim AS build
WORKDIR /app
COPY package*.json ./
COPY prisma ./prisma
RUN npm ci
COPY . .
RUN npm run build

FROM node:20-slim AS production
WORKDIR /app
ENV NODE_ENV=production
COPY package*.json ./
COPY prisma ./prisma
RUN npm ci --omit=dev && npx prisma generate
COPY --from=build /app/dist ./dist

# Cloud Run sets PORT itself; main.ts already reads process.env.PORT.
CMD ["node", "dist/main"]
