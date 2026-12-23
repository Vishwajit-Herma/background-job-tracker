# syntax=docker/dockerfile:1

FROM python:3.14-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_NO_CACHE=1 \
    PATH="/app/.venv/bin:$PATH"

# Create non-root user with home directory and writable app directory
RUN groupadd -r appuser \
    && useradd -r -m -g appuser appuser \
    && mkdir -p /app \
    && chown appuser:appuser /app

# Install uv (kept for docker-compose dev commands using `uv run`)
COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv

WORKDIR /app
USER appuser

# 1. Dependency files first for Docker layer caching
COPY --chown=appuser:appuser pyproject.toml uv.lock README.md ./

# Install dependencies into .venv (excluding root project package to cache dependencies)
RUN uv sync --frozen --no-dev --no-install-project

# 2. Copy application code
COPY --chown=appuser:appuser . .

# Install root project package and compile bytecode
RUN uv sync --frozen --no-dev

# Collect static assets during build
RUN DJANGO_SETTINGS_MODULE=config.settings.prod \
    DJANGO_SECRET_KEY=dummy-build-key \
    python manage.py collectstatic --noinput

# Add Render startup script
COPY --chown=appuser:appuser --chmod=755 start-render.sh /app/start-render.sh

EXPOSE 10000

CMD ["/app/start-render.sh"]
