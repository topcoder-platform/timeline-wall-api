# syntax=docker/dockerfile:1.7
ARG NODE_VERSION=26.13.1
FROM node:${NODE_VERSION}-alpine AS build
WORKDIR /timeline-wall-api
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm test && npm prune --omit=dev
# This upstream development lock is not the installed dependency graph.
# Keep actual package.json metadata and the consumer lockfile intact.
RUN rm -f node_modules/tc-core-library-js/pnpm-lock.yaml

FROM alpine:3.24 AS production
ARG NODE_VERSION
ENV NODE_ENV=production
WORKDIR /timeline-wall-api
RUN apk upgrade --no-cache \
    && apk add --no-cache 'libcrypto3>=3.5.9-r1' 'libssl3>=3.5.9-r1' ca-certificates 'nodejs-current~26.13.1' "zlib>=1.4-r0" \
    && addgroup -S -g 10001 app \
    && adduser -S -D -u 10001 -G app -h /home/app app
COPY --from=build --chown=app:app /timeline-wall-api/package.json /timeline-wall-api/package-lock.json ./
COPY --from=build --chown=app:app /timeline-wall-api/node_modules ./node_modules
COPY --from=build --chown=app:app /timeline-wall-api/src ./src
COPY --from=build --chown=app:app /timeline-wall-api/app.js /timeline-wall-api/config.js /timeline-wall-api/constants.js /timeline-wall-api/routes-bootstrap.js ./
# Public RDS roots for verified PostgreSQL connections.
ADD --checksum=sha256:b1711d12bae51838581281e23b6cb97b1074016873b4dafc80ed14002462dd77 --chmod=0444 \
    https://truststore.pki.rds.amazonaws.com/us-east-1/us-east-1-bundle.pem /etc/ssl/certs/rds-us-east-1.pem

USER app
EXPOSE 3001
CMD ["node", "app.js"]
