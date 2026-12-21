#!/bin/bash
# InvoicePlane Log Viewer
# View application, PHP, and Apache logs inside the container

set -euo pipefail

APP_LOG_DIR="/var/www/html/application/logs"
APACHE_LOG_DIR="/var/log/apache2"
LOG_TYPE="app"
FOLLOW=false
LINES=50

usage() {
    cat << EOF
Usage: logs [OPTIONS]

View InvoicePlane application, PHP, and Apache logs

OPTIONS:
    -f, --follow        Follow log output (tail -f)
    -n, --lines N       Show last N lines (default: 50)
    -p, --php           View PHP error log (/var/log/apache2/php_errors.log)
    -a, --apache        View Apache error log (/var/log/apache2/error.log)
    -h, --help          Show this help message

EXAMPLES:
    logs                # Show last 50 lines of InvoicePlane app log
    logs -f             # Follow InvoicePlane app log
    logs -n 100 -p      # Show last 100 lines of PHP error log
    logs -a -f          # Follow Apache error log
EOF
    exit 0
}

# Parse arguments safely
while [[ $# -gt 0 ]]; do
    case "$1" in
        -f|--follow)
            FOLLOW=true
            shift
            ;;
        -n|--lines)
            if [[ -z "${2:-}" ]] || [[ ! "$2" =~ ^[0-9]+$ ]]; then
                echo "Error: --lines requires a positive integer." >&2
                exit 1
            fi
            LINES="$2"
            shift 2
            ;;
        -p|--php)
            LOG_TYPE="php"
            shift
            ;;
        -a|--apache)
            LOG_TYPE="apache"
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage
            ;;
    esac
done

# Determine target log file
case "$LOG_TYPE" in
    app)
        LOG_FILE=$(find "${APP_LOG_DIR}" -maxdepth 1 -name 'log-*.php' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2- || true)
        if [[ -z "$LOG_FILE" ]]; then
            echo "No InvoicePlane application log files found in ${APP_LOG_DIR}" >&2
            exit 1
        fi
        ;;
    php)
        LOG_FILE="${APACHE_LOG_DIR}/php_errors.log"
        ;;
    apache)
        LOG_FILE="${APACHE_LOG_DIR}/error.log"
        ;;
esac

if [[ ! -f "$LOG_FILE" ]]; then
    echo "Log file not found: ${LOG_FILE}" >&2
    exit 1
fi

echo "Viewing: $LOG_FILE"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Output logs (filtering out CodeIgniter's PHP security header line)
if [[ "$FOLLOW" = true ]]; then
    tail -n "$LINES" -f "$LOG_FILE" | grep --line-buffered -v "^<?php defined('BASEPATH')" || true
else
    tail -n "$LINES" "$LOG_FILE" | grep -v "^<?php defined('BASEPATH')" || true
fi
#!/bin/bash
# InvoicePlane Log Viewer
# View application, PHP, and Apache logs inside the container

set -euo pipefail

APP_LOG_DIR="/var/www/html/application/logs"
APACHE_LOG_DIR="/var/log/apache2"
LOG_TYPE="app"
FOLLOW=false
LINES=50

usage() {
    cat << EOF
Usage: logs [OPTIONS]

View InvoicePlane application, PHP, and Apache logs

OPTIONS:
    -f, --follow        Follow log output (tail -f)
    -n, --lines N       Show last N lines (default: 50)
    -p, --php           View PHP error log (/var/log/apache2/php_errors.log)
    -a, --apache        View Apache error log (/var/log/apache2/error.log)
    -h, --help          Show this help message

EXAMPLES:
    logs                # Show last 50 lines of InvoicePlane app log
    logs -f             # Follow InvoicePlane app log
    logs -n 100 -p      # Show last 100 lines of PHP error log
    logs -a -f          # Follow Apache error log
EOF
    exit 0
}

# Parse arguments safely
while [[ $# -gt 0 ]]; do
    case "$1" in
        -f|--follow)
            FOLLOW=true
            shift
            ;;
        -n|--lines)
            if [[ -z "${2:-}" ]] || [[ ! "$2" =~ ^[0-9]+$ ]]; then
                echo "Error: --lines requires a positive integer." >&2
                exit 1
            fi
            LINES="$2"
            shift 2
            ;;
        -p|--php)
            LOG_TYPE="php"
            shift
            ;;
        -a|--apache)
            LOG_TYPE="apache"
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage
            ;;
    esac
done

# Determine target log file
case "$LOG_TYPE" in
    app)
        LOG_FILE=$(find "${APP_LOG_DIR}" -maxdepth 1 -name 'log-*.php' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2- || true)
        if [[ -z "$LOG_FILE" ]]; then
            echo "No InvoicePlane application log files found in ${APP_LOG_DIR}" >&2
            exit 1
        fi
        ;;
    php)
        LOG_FILE="${APACHE_LOG_DIR}/php_errors.log"
        ;;
    apache)
        LOG_FILE="${APACHE_LOG_DIR}/error.log"
        ;;
esac

if [[ ! -f "$LOG_FILE" ]]; then
    echo "Log file not found: ${LOG_FILE}" >&2
    exit 1
fi

echo "Viewing: $LOG_FILE"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Output logs (filtering out CodeIgniter's PHP security header line)
if [[ "$FOLLOW" = true ]]; then
    tail -n "$LINES" -f "$LOG_FILE" | grep --line-buffered -v "^<?php defined('BASEPATH')"
else
    tail -n "$LINES" "$LOG_FILE" | grep -v "^<?php defined('BASEPATH')" || true
fi
