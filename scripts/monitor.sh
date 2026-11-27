#!/usr/bin/env bash
# Мониторинг systemd-сервиса: статус, журнал при падении, ошибки в syslog за час.
# Использование: ./monitor.sh <service>

set -Eeuo pipefail

SCRIPT_NAME="$(basename "$0")"

LOG_FILE="${LOG_FILE:-/var/log/syslog}"
WINDOW_MINUTES="${WINDOW_MINUTES:-60}"
ERROR_PATTERN="${ERROR_PATTERN:-error|fail|crit|panic|fatal}"
JOURNAL_LINES="${JOURNAL_LINES:-10}"

info()  { printf '[INFO]  %s\n' "$*"; }
warn()  { printf '[WARN]  %s\n' "$*" >&2; }
error() { printf '[ERROR] %s\n' "$*" >&2; }

usage() {
  cat <<EOF
Использование: ${SCRIPT_NAME} <service>

Аргументы:
  <service>   имя systemd-юнита (например: docker, nginx, ssh)

Переменные окружения:
  LOG_FILE        путь к логу          (по умолчанию: ${LOG_FILE})
  WINDOW_MINUTES  окно анализа, минут  (по умолчанию: ${WINDOW_MINUTES})
  ERROR_PATTERN   ERE-шаблон ошибок    (по умолчанию: ${ERROR_PATTERN})
  JOURNAL_LINES   строк журнала        (по умолчанию: ${JOURNAL_LINES})

Примеры:
  ${SCRIPT_NAME} docker
  WINDOW_MINUTES=30 ${SCRIPT_NAME} nginx
EOF
}

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    error "не найдена утилита '$1'. Установите её или запустите скрипт на Linux-хосте."
    exit 3
  fi
}

count_recent_errors() {
  local log_file="$1"
  local cutoff_syslog cutoff_iso count

  if [[ ! -e "$log_file" ]]; then
    printf 'n/a (файл %s отсутствует)\n' "$log_file"
    return 0
  fi
  if [[ ! -r "$log_file" ]]; then
    printf 'n/a (нет прав на чтение %s)\n' "$log_file"
    return 0
  fi
  if [[ ! -s "$log_file" ]]; then
    printf '0 (файл пуст)\n'
    return 0
  fi

  # %e даёт день с ведущим пробелом, как в traditional syslog
  cutoff_syslog="$(date -d "-${WINDOW_MINUTES} minutes" '+%b %e %H:%M:%S' 2>/dev/null || true)"
  cutoff_iso="$(date -d "-${WINDOW_MINUTES} minutes" '+%Y-%m-%dT%H:%M:%S' 2>/dev/null || true)"

  count="$(grep -aiE -- "$ERROR_PATTERN" "$log_file" 2>/dev/null \
    | awk -v cs="$cutoff_syslog" -v ci="$cutoff_iso" '
        /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]/ {
          if (ci == "" || substr($0, 1, 19) >= ci) { n++ }
          next
        }
        /^[A-Z][a-z][a-z] [ 0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]/ {
          if (cs == "" || substr($0, 1, 15) >= cs) { n++ }
          next
        }
        END { print n + 0 }
      ')" || count=0

  printf '%s\n' "${count:-0}"
}

main() {
  if [[ $# -ne 1 ]]; then
    error "ожидается ровно один аргумент - имя сервиса"
    usage
    exit 2
  fi

  local service="$1"

  case "$service" in
    -h|--help|help)
      usage
      exit 0
      ;;
  esac

  if [[ ! "$service" =~ ^[A-Za-z0-9@._:-]+$ ]]; then
    error "некорректное имя сервиса: '$service'"
    exit 2
  fi

  require_cmd systemctl
  require_cmd journalctl

  info "хост: $(hostname 2>/dev/null || echo unknown) | сервис: ${service}"

  if ! systemctl cat "${service}" >/dev/null 2>&1; then
    warn "юнит '${service}' не найден в systemd"
    printf '  %-22s %s\n' "Статус:" "not-found"
    printf '  %-22s %s\n' "Ошибок за ${WINDOW_MINUTES} мин:" "$(count_recent_errors "$LOG_FILE")"
    exit 1
  fi

  local status
  status="$(systemctl is-active "${service}" 2>/dev/null || true)"
  [[ -z "$status" ]] && status="unknown"

  printf '  %-22s %s\n' "Статус:" "${status}"

  if [[ "$status" != "active" ]]; then
    warn "сервис '${service}' не активен (${status}) - последние ${JOURNAL_LINES} строк журнала:"
    echo "-------------------------------------------------------------------"
    if ! journalctl -u "${service}" -n "${JOURNAL_LINES}" --no-pager 2>/dev/null; then
      warn "журнал недоступен (нет прав или journald не используется)"
    fi
    echo "-------------------------------------------------------------------"
  fi

  printf '  %-22s %s\n' "Ошибок за ${WINDOW_MINUTES} мин:" "$(count_recent_errors "$LOG_FILE")"

  if [[ "$status" == "active" ]]; then
    info "сервис '${service}' работает"
    exit 0
  fi

  error "сервис '${service}' не работает"
  exit 1
}

main "$@"
