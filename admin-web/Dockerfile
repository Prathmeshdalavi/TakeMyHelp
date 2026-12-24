FROM node:22-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
ARG VITE_API_BASE_URL=/api/v1
ARG VITE_MAPS_REMOTE_URL=
ENV VITE_API_BASE_URL=$VITE_API_BASE_URL VITE_MAPS_REMOTE_URL=$VITE_MAPS_REMOTE_URL
RUN npm run build

FROM nginx:1.30-alpine
# Where nginx forwards /api/, e.g. http://backend:8080 . Set it for each environment.
ENV API_UPSTREAM=http://backend:8080
# Extra Content-Security-Policy parts, empty unless the Maps integration needs them. Each non-empty value
# starts with a space; the two directives end with "; ". See docs/maps-integration-setup.md.
ENV CSP_SCRIPT_EXTRA="" CSP_STYLE_EXTRA="" CSP_IMG_EXTRA="" CSP_CONNECT_EXTRA="" CSP_FONT_DIRECTIVE="" CSP_WORKER_DIRECTIVE="" CSP_REFERRER_POLICY="no-referrer"
COPY nginx.conf.template /etc/nginx/templates/default.conf.template
RUN mkdir -p /etc/nginx/maps-remote.d
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1
