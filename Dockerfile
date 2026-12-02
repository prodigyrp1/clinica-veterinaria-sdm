FROM ghcr.io/astral-sh/uv:0.10.12 AS uv
FROM mysql:8.4-oraclelinux9

COPY --from=uv /uv /usr/local/bin/uv
ENV UV_PYTHON_INSTALL_DIR=/opt/python \
    UV_LINK_MODE=copy \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PATH=/opt/venv/bin:$PATH
WORKDIR /opt/clinica

COPY requirements.txt .
RUN uv venv --managed-python --python 3.14 /opt/venv \
    && uv pip install --no-cache --python /opt/venv/bin/python -r requirements.txt

COPY api_clinica ./api_clinica
COPY api_governo ./api_governo
COPY frontend ./frontend
COPY scripts ./scripts
COPY database/banco1.sql /docker-entrypoint-initdb.d/01-clinica.sql
COPY deploy ./deploy

EXPOSE 10000
ENTRYPOINT ["/bin/bash", "/opt/clinica/deploy/start.sh"]
