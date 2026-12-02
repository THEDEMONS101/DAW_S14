# product_service — Django + DRF + Docker + PostgreSQL

## Arquitectura
Host (Windows) :8000 ──> [red app_net (bridge)]
                            ├── web  (Django 5.2 + Gunicorn, usuario no-root)
                            └── db   (postgres:15-alpine, volumen postgres_data)
                         (db NO expone puertos al host)

## Puesta en marcha
1. cp .env.example .env  (y completar valores)
2. docker compose up --build -d
3. docker compose exec web python manage.py migrate
4. Abrir http://localhost:8000/health/  -> {"status":"ok","database":"up"}

## Endpoints
| Método | Ruta | Descripción |
|---|---|---|
| GET | /health/ | Health check (200 ok / 503 BD caída) |
| GET | /api/products/ | Lista productos |
| POST | /api/products/ | Crea producto |
| GET | /api/products/{id}/ | Detalle |
| PUT/PATCH | /api/products/{id}/ | Actualiza |
| DELETE | /api/products/{id}/ | Elimina |
| GET | /admin/ | Admin Django |

## Decisiones técnicas
- Multi-stage build: builder instala en /opt/venv, runtime solo copia el venv.
- Usuario `app` no-root por seguridad.
- `requirements.txt` copiado antes del código para cache de capas.
- `--no-cache-dir` y `--only-binary :all:` en pip.
- Credenciales vía `.env` (nunca en el YAML ni en el repo).
- `db` sin puertos publicados + red interna `app_net`.
- `depends_on: service_healthy` + `pg_isready` para evitar conexiones prematuras.
- `HEALTHCHECK` en Dockerfile y `/health/` verifica la BD (503 si cae).
- Gunicorn con 3 workers y logs a stdout.

## No versionado
.env, db.sqlite3, __pycache__/, venv/, staticfiles/