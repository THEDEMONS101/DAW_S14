# syntax=docker/dockerfile:1

# =========================================================
# ETAPA 1: builder -> instala dependencias en un venv aislado
# =========================================================
FROM python:3.11-slim AS builder

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

# Copiar SOLO requirements.txt primero:
# si el código cambia pero las dependencias no, esta capa se reutiliza.
COPY requirements.txt .

# --only-binary :all: -> falla rápido si algún paquete no tiene wheel precompilado
# (la imagen slim no tiene compiladores ni pg_config, así que compilar fallaría igual)
RUN python -m venv /opt/venv \
    && /opt/venv/bin/pip install --upgrade pip \
    && /opt/venv/bin/pip install --no-cache-dir --only-binary :all: -r requirements.txt

# =========================================================
# ETAPA 2: runtime -> imagen final, mínima y sin root
# =========================================================
FROM python:3.11-slim AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH"

# curl: necesario para el HEALTHCHECK.
# groupadd/useradd 'app': el contenedor NO corre como root.
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system app \
    && useradd --system --gid app --home-dir /app --shell /usr/sbin/nologin app

WORKDIR /app

# Solo el venv ya resuelto desde el builder (sin pip cache, sin compiladores)
COPY --from=builder /opt/venv /opt/venv

# Código de la app con propietario 'app'
COPY --chown=app:app . .

# Directorio de estáticos (necesario para collectstatic)
RUN mkdir -p /app/staticfiles && chown -R app:app /app/staticfiles

# Cambia a usuario no-root ANTES de exponer/servir
USER app

EXPOSE 8000

# Docker consulta /health/ cada 30s. 503 -> unhealthy.
# start-period da 40s a Django para arrancar antes de empezar a contar fallos.
HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
    CMD curl -fsS http://127.0.0.1:8000/health/ || exit 1

# Gunicorn (nunca runserver en contenedor). 3 workers, logs a stdout.
CMD ["gunicorn", "product_service.wsgi:application", \
     "--bind", "0.0.0.0:8000", \
     "--workers", "3", \
     "--access-logfile", "-", \
     "--error-logfile", "-"]