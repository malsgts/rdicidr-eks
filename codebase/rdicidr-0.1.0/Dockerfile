FROM node:24-bookworm-slim@sha256:115c0283a4266dd3efe6c0cd3841738842d8fd66fb8b4fd2eebbaee2ff7d27b8 AS builder
WORKDIR /app
COPY package.json package-lock.json .npmrc ./
RUN npm ci --ignore-scripts
COPY . .
# External runtime scripts work with the strict Content-Security-Policy.
RUN INLINE_RUNTIME_CHUNK=false npm run build

FROM cgr.dev/chainguard/nginx@sha256:faf8c04a996ab78cbdb2a94afbf5ab8c7c3eeaba04a250bf6cd32ddcc4576af5
COPY --from=builder /app/build/ /usr/share/nginx/html/
COPY nginx.conf /etc/nginx/nginx.conf
USER 65532:65532
EXPOSE 443
ENTRYPOINT ["nginx", "-g", "daemon off;"]
