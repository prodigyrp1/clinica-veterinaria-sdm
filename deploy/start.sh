#!/usr/bin/env bash
set -euo pipefail

: "${DEMO_PASSWORD:?Defina DEMO_PASSWORD com pelo menos 12 caracteres}"
if (( ${#DEMO_PASSWORD} < 12 )); then
    echo "DEMO_PASSWORD precisa ter pelo menos 12 caracteres." >&2
    exit 1
fi

new_secret() {
    python -c 'import secrets; print(secrets.token_hex(32))'
}

export MYSQL_ROOT_HOST=localhost
export MYSQL_ROOT_PASSWORD="${MYSQL_ROOT_PASSWORD:-$(new_secret)}"
export MYSQL_DATABASE=clinica_vet MYSQL_USER=clinica_app
export MYSQL_PASSWORD="${MYSQL_PASSWORD:-$(new_secret)}"
export DB_NAME="$MYSQL_DATABASE" DB_USER="$MYSQL_USER" DB_PASSWORD="$MYSQL_PASSWORD"
export DB_HOST=localhost DB_PORT=3306 DB_UNIX_SOCKET=/var/run/mysqld/mysqld.sock
export PORT="${PORT:-10000}"
export JWT_SECRET="${JWT_SECRET:-$(new_secret)}"
export GOVERNO_API_KEY="${GOVERNO_API_KEY:-$(new_secret)}"
export GOVERNO_URL="http://127.0.0.1:$PORT/governo"
export CLINICA_PUBLIC_URL="${CLINICA_PUBLIC_URL:-${RENDER_EXTERNAL_URL:-http://127.0.0.1:$PORT}}"

state_dir="${CLINICA_STATE_DIR:-/var/lib/clinica}"
mkdir -p "$state_dir/mysql" "$state_dir/governo"
chown 10001:10001 "$state_dir/governo"
chmod 700 "$state_dir/governo"
export GOVERNO_DB="$state_dir/governo/governo.sqlite3"

/usr/local/bin/docker-entrypoint.sh mysqld \
    --datadir="$state_dir/mysql" --skip-networking --socket="$DB_UNIX_SOCKET" \
    --mysqlx=0 --skip-log-bin --performance-schema=OFF \
    --innodb-buffer-pool-size=32M --innodb-redo-log-capacity=64M \
    --max-connections=20 --table-open-cache=128 &
mysql_pid=$!

terminate() {
    local pid="$1" account="$2"
    if ! kill "$pid" 2>/dev/null; then
        gosu "$account" /opt/venv/bin/python -c \
            'import os, signal, sys; os.kill(int(sys.argv[1]), signal.SIGTERM)' \
            "$pid" 2>/dev/null || true
    fi
}

cleanup() {
    if [[ -n "${web_pid:-}" ]]; then
        terminate "$web_pid" 10001:10001
        wait "$web_pid" 2>/dev/null || true
    fi
    terminate "$mysql_pid" mysql
    wait "$mysql_pid" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 0' TERM INT

echo "Aguardando o MySQL concluir a inicialização."
for ((attempt=0; attempt<120; attempt++)); do
    # Render pode limitar sinais entre usuários, mesmo para o processo inicial.
    if [[ ! -d "/proc/$mysql_pid" ]]; then
        echo "O MySQL encerrou durante a inicialização." >&2
        exit 1
    fi

    # O servidor temporário da imagem usa o mesmo socket em outro processo.
    if [[ -r "/proc/$mysql_pid/comm" && $(< "/proc/$mysql_pid/comm") == mysqld ]]; then
        if MYSQL_PWD="$DB_PASSWORD" mysql --protocol=SOCKET --socket="$DB_UNIX_SOCKET" \
            --connect-timeout=2 -u "$DB_USER" "$DB_NAME" \
            -Nse "SELECT 1 FROM sessao LIMIT 0"; then
            break
        fi
    fi
    sleep 1
done
if (( attempt == 120 )); then
    echo "O MySQL não ficou disponível em 120 segundos." >&2
    exit 1
fi
echo "Esquema MySQL disponível. Preparando a conta de demonstração."

gosu 10001:10001 /opt/venv/bin/python -m scripts.demo
gosu 10001:10001 /opt/venv/bin/python -m uvicorn deploy.web:app \
    --host 0.0.0.0 --port "$PORT" --limit-concurrency 16 &
web_pid=$!
wait -n "$mysql_pid" "$web_pid"
