FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /srv/app
RUN groupadd --system app && useradd --system --gid app --no-create-home app
COPY requirements-linux.txt .
RUN --mount=type=bind,source=wheelhouse,target=/wheels pip install --no-index --require-hashes --no-cache-dir --find-links=/wheels -r requirements-linux.txt
RUN --mount=type=bind,target=/src cp -R /src/core /src/static /src/manage.py . && AP_DEV=1 python manage.py collectstatic --noinput && chmod -R a+rX /srv/app
USER app
CMD ["gunicorn","--bind=0.0.0.0:8000","--workers=2","--threads=2","--timeout=30","--limit-request-line=4096","--limit-request-fields=60","core.wsgi:application"]
