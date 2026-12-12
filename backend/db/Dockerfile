# Lowlight database image: PostgreSQL 16.
# The schema and all catalog data (venues, menus, categories) are created by the backend's
# Flyway migrations (src/main/resources/db/migration) on first start — the apps hold no data.
FROM postgres:16-alpine

ENV POSTGRES_INITDB_ARGS="--encoding=UTF8 --locale=C.UTF-8" \
    TZ=Asia/Almaty \
    PGTZ=Asia/Almaty

LABEL org.opencontainers.image.title="lowlight-postgres" \
      org.opencontainers.image.description="PostgreSQL 16 for the Lowlight delivery backend"
