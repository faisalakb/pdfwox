FROM node:22-bookworm-slim AS builder
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1
RUN npm install --global pnpm@10.34.1
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
COPY scripts/copy-wasm.mjs ./scripts/
RUN pnpm install --frozen-lockfile

COPY . .
# The postinstall script tolerates missing assets. Require fresh copies here.
RUN rm -f public/qpdf.js public/qpdf.wasm && pnpm run wasm:copy && test -s public/qpdf.js && test -s public/qpdf.wasm

ARG NEXT_PUBLIC_SITE_URL=https://staging.pdfwox.com
ENV NEXT_PUBLIC_SITE_URL=${NEXT_PUBLIC_SITE_URL} PDFWOX_STANDALONE=1
RUN pnpm run build && test -s .next/standalone/server.js

FROM node:22-bookworm-slim AS runtime
WORKDIR /app
ARG NEXT_PUBLIC_SITE_URL=https://staging.pdfwox.com
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 HOSTNAME=0.0.0.0 PORT=3000 NEXT_PUBLIC_SITE_URL=${NEXT_PUBLIC_SITE_URL}
COPY --from=builder --chown=node:node /app/.next/standalone/ ./
COPY --from=builder --chown=node:node /app/.next/static/ ./.next/static/
COPY --from=builder --chown=node:node /app/public/ ./public/
USER node
EXPOSE 3000
CMD ["node", "server.js"]
