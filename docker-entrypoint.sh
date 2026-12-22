#!/bin/bash
set -euo pipefail

# Function to log messages
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*"
}

# Safely escape strings for sed replacement (escapes \, &, and |)
escape_sed() {
    printf '%s' "$1" | sed -e 's/[\\&|]/\\&/g'
}

# Safely escape strings for single-quoted PHP literals (escapes \ and ')
escape_php_single_quote() {
    printf '%s' "$1" | sed -e "s/\\\\/\\\\\\\\/g" -e "s/'/\\\\'/g"
}

# Function to wait for database
wait_for_db() {
    local db_host="${IP_DB_HOSTNAME:-${DB_HOST:-}}"
    local db_port="${IP_DB_PORT:-${DB_PORT:-3306}}"

    if [ -n "${db_host}" ]; then
        log "Waiting for database at ${db_host}:${db_port}..."
        local timeout=60
        while ! mysqladmin ping -h"${db_host}" -P"${db_port}" --skip-ssl --silent >/dev/null 2>&1; do
            timeout=$((timeout - 1))
            if [ $timeout -eq 0 ]; then
                log "ERROR: Database connection timeout!"
                exit 1
            fi
            sleep 1
        done
        log "Database is ready!"
    fi
}

# Helper function to safely update or append any key in ipconfig.php (compatible with read_only: true)
update_ipconfig_key() {
    local file="$1"
    local key="$2"
    local raw_value="$3"
    local safe_value
    safe_value=$(escape_sed "${raw_value}")

    if grep -q "^${key}=" "${file}"; then
        local tmp_file
        tmp_file=$(mktemp /tmp/ipconfig.XXXXXX)
        sed "s|^${key}=.*|${key}=${safe_value}|" "${file}" > "${tmp_file}"
        cat "${tmp_file}" > "${file}"
        rm -f "${tmp_file}"
    else
        printf '%s=%s\n' "${key}" "${raw_value}" >> "${file}"
    fi
}

# Helper function to safely set ipconfig value (only if current value is empty)
set_ipconfig_value() {
    local file="$1"
    local key="$2"
    local raw_value="$3"
    local current_value

    current_value=$(grep "^${key}=" "${file}" | cut -d'=' -f2- || true)

    if [ -z "${current_value}" ] || [ "${current_value}" = "''" ] || [ "${current_value}" = '""' ]; then
        update_ipconfig_key "${file}" "${key}" "${raw_value}"
        return 0
    fi
    return 1
}

# Function to setup InvoicePlane configuration
setup_config() {
    local db_config="/var/www/html/application/config/database.php"
    local ip_config="/var/www/html/ipconfig.php"
    local config_config="/var/www/html/application/config/config.php"

    # Prepare writable directories & PHP error log
    mkdir -p \
        /var/www/html/uploads/archive \
        /var/www/html/uploads/customer_files \
        /var/www/html/uploads/temp \
        /var/www/html/application/logs \
        /var/www/html/storage/framework/sessions \
        /var/www/html/storage/temp

    chown -R www-data:www-data \
        /var/www/html/uploads \
        /var/www/html/application/logs \
        /var/www/html/storage 2>/dev/null || true

    touch /var/log/apache2/php_errors.log
    chown www-data:www-data /var/log/apache2/php_errors.log

    # Create ipconfig.php if it doesn't exist OR is empty (e.g. from touch data/ipconfig.php)
    if [ ! -s "${ip_config}" ]; then
        log "Creating ipconfig.php..."
        if [ -f "/var/www/html/ipconfig.php.example" ]; then
            cat /var/www/html/ipconfig.php.example > "${ip_config}"
            log "ipconfig.php created from example"
        else
            log "ipconfig.php.example not found, generating default ipconfig.php template..."
            cat << 'EOF' > "${ip_config}"
<?php exit('No direct script access allowed'); ?>
IP_URL=
ENABLE_DEBUG=false
DISABLE_SETUP=false
REMOVE_INDEXPHP=false
DB_HOSTNAME=
DB_USERNAME=
DB_PASSWORD=
DB_DATABASE=
DB_PORT=3306
SETUP_COMPLETED=false
EOF
        fi
        chown www-data:www-data "${ip_config}" 2>/dev/null || true
        chmod 640 "${ip_config}" 2>/dev/null || true
    fi

    # Configure ipconfig.php values from environment variables
    if [ -f "${ip_config}" ] && [ -w "${ip_config}" ]; then
        log "Configuring ipconfig.php from environment variables..."

        # Direct overwrite settings
        local direct_vars=(
            "IP_URL"
            "ENABLE_DEBUG"
            "CI_ENV"
            "X_FRAME_OPTIONS"
            "ENABLE_X_CONTENT_TYPE_OPTIONS"
            "SESS_REGENERATE_DESTROY"
            "DISABLE_SETUP"
            "REMOVE_INDEXPHP"
            "SESS_EXPIRATION"
            "SESS_MATCH_IP"
            "ENABLE_INVOICE_DELETION"
            "DISABLE_READ_ONLY"
            "SUMEX_SETTINGS"
            "SUMEX_URL"
        )

        for var in "${direct_vars[@]}"; do
            if [ -n "${!var:-}" ]; then
                update_ipconfig_key "${ip_config}" "${var}" "${!var}"
                log "  Set ${var}=${!var}"
            fi
        done

        # Database settings in ipconfig.php - only if empty (setup wizard sets these)
        if [ -n "${IP_DB_HOSTNAME:-}" ]; then
            if set_ipconfig_value "${ip_config}" "DB_HOSTNAME" "'${IP_DB_HOSTNAME}'"; then
                log "  Set DB_HOSTNAME=${IP_DB_HOSTNAME}"
            fi
        fi

        if [ -n "${IP_DB_USERNAME:-}" ]; then
            if set_ipconfig_value "${ip_config}" "DB_USERNAME" "'${IP_DB_USERNAME}'"; then
                log "  Set DB_USERNAME=${IP_DB_USERNAME}"
            fi
        fi

        if [ -n "${IP_DB_PASSWORD:-}" ]; then
            if set_ipconfig_value "${ip_config}" "DB_PASSWORD" "'${IP_DB_PASSWORD}'"; then
                log "  Set DB_PASSWORD=***"
            fi
        fi

        if [ -n "${IP_DB_DATABASE:-}" ]; then
            if set_ipconfig_value "${ip_config}" "DB_DATABASE" "'${IP_DB_DATABASE}'"; then
                log "  Set DB_DATABASE=${IP_DB_DATABASE}"
            fi
        fi

        if [ -n "${IP_DB_PORT:-}" ]; then
            if set_ipconfig_value "${ip_config}" "DB_PORT" "${IP_DB_PORT}"; then
                log "  Set DB_PORT=${IP_DB_PORT}"
            fi
        fi

        if [ -n "${LEGACY_CALCULATION:-}" ]; then
            if set_ipconfig_value "${ip_config}" "LEGACY_CALCULATION" "${LEGACY_CALCULATION}"; then
                log "  Set LEGACY_CALCULATION=${LEGACY_CALCULATION}"
            fi
        fi

        # Auto-disable setup if completed (unless explicitly overridden)
        local setup_completed
        local disable_setup
        setup_completed=$(grep "^SETUP_COMPLETED=" "${ip_config}" | cut -d'=' -f2 || true)
        disable_setup=$(grep "^DISABLE_SETUP=" "${ip_config}" | cut -d'=' -f2 || true)

        if [ "${setup_completed}" = "true" ] && [ "${disable_setup}" != "true" ] && [ -z "${DISABLE_SETUP:-}" ]; then
            log "Setup completed, automatically disabling setup wizard for security"
            update_ipconfig_key "${ip_config}" "DISABLE_SETUP" "true"
        fi

        chown www-data:www-data "${ip_config}" 2>/dev/null || true
        chmod 640 "${ip_config}" 2>/dev/null || true
        log "ipconfig.php configuration complete"
    else
        log "ipconfig.php is missing or read-only. Skipping environment variable injection."
    fi

    # Configure proxy headers support in CodeIgniter (only if config.php is writable)
    if [ -f "${config_config}" ] && [ -w "${config_config}" ]; then
        log "Configuring proxy header support..."
        if ! grep -q "proxy_ips" "${config_config}"; then
            local tmp_config
            tmp_config=$(mktemp /tmp/config.php.XXXXXX)
            sed "/\$config\['index_page'\]/a \$config['proxy_ips'] = '';" "${config_config}" > "${tmp_config}"
            cat "${tmp_config}" > "${config_config}"
            rm -f "${tmp_config}"
        fi
        log "Proxy configuration updated"
    fi

    # Create database.php safely with escaped PHP strings (only if target is writable)
    if { [ ! -f "${db_config}" ] || [ "${FORCE_CONFIG_UPDATE:-false}" = "true" ]; } && [ -w "$(dirname "${db_config}")" ]; then
        log "Setting up database configuration..."

        if [ -n "${IP_DB_HOSTNAME:-}" ] && [ -n "${IP_DB_DATABASE:-}" ] && [ -n "${IP_DB_USERNAME:-}" ] && [ -n "${IP_DB_PASSWORD:-}" ]; then
            local safe_host safe_user safe_pass safe_db safe_prefix
            safe_host=$(escape_php_single_quote "${IP_DB_HOSTNAME}")
            safe_user=$(escape_php_single_quote "${IP_DB_USERNAME}")
            safe_pass=$(escape_php_single_quote "${IP_DB_PASSWORD}")
            safe_db=$(escape_php_single_quote "${IP_DB_DATABASE}")
            safe_prefix=$(escape_php_single_quote "${IP_DB_PREFIX:-ip_}")

            cat > "${db_config}" << EOF
<?php
defined('BASEPATH') OR exit('No direct script access allowed');

\$active_group = 'default';
\$query_builder = TRUE;

\$db['default'] = array(
    'dsn'   => '',
    'hostname' => '${safe_host}',
    'username' => '${safe_user}',
    'password' => '${safe_pass}',
    'database' => '${safe_db}',
    'dbdriver' => 'mysqli',
    'dbprefix' => '${safe_prefix}',
    'pconnect' => FALSE,
    'db_debug' => FALSE,
    'cache_on' => FALSE,
    'cachedir' => '',
    'char_set' => 'utf8',
    'dbcollat' => 'utf8_general_ci',
    'swap_pre' => '',
    'encrypt' => FALSE,
    'compress' => FALSE,
    'stricton' => FALSE,
    'failover' => array(),
    'save_queries' => TRUE
);
EOF
            chown www-data:www-data "${db_config}" 2>/dev/null || true
            chmod 640 "${db_config}" 2>/dev/null || true
            log "Database configuration created successfully"
        else
            log "WARNING: Database environment variables not set. Please configure manually."
        fi
    else
        log "Database configuration already exists or directory is read-only. Skipping setup."
    fi
}

# Function to configure proxy networks with CIDR validation (writes to /tmp for read_only: true)
configure_proxy_networks() {
    local remoteip_conf="/tmp/apache-remoteip.conf"
    local https_conf="/tmp/https-detection.conf"

    : > "${remoteip_conf}"
    : > "${https_conf}"

    if [ -n "${PROXY_NETWORKS:-}" ]; then
        log "Configuring trusted proxy networks: ${PROXY_NETWORKS}"
        local if_condition=""

        for network in ${PROXY_NETWORKS}; do
            # Validate IPv4/IPv6 IP or CIDR format to prevent Apache config injection
            if [[ ! "${network}" =~ ^[0-9a-fA-F:.]+(/[0-9]{1,3})?$ ]]; then
                log "WARNING: Skipping invalid PROXY_NETWORKS entry: ${network}"
                continue
            fi

            log "  Adding trusted proxy network: ${network}"
            echo "RemoteIPInternalProxy ${network}" >> "${remoteip_conf}"

            if [ -n "${if_condition}" ]; then
                if_condition="${if_condition} || "
            fi
            if_condition="${if_condition}%{CONN_REMOTE_ADDR} -ipmatch '${network}'"
        done

        if [ -n "${if_condition}" ]; then
            log "Configuring secure HTTPS detection behind reverse proxy"
            cat > "${https_conf}" << EOF
# Secure HTTPS detection behind reverse proxy
<If "${if_condition}">
    SetEnvIf X-Forwarded-Proto "https" HTTPS=on
</If>
EOF
        fi

        log "Proxy network configuration complete"
    else
        log "No PROXY_NETWORKS specified, using defaults from image"
    fi
}

# Function to install e-invoice templates
install_einvoice_templates() {
    if [ -n "${INSTALL_EINVOICE_TEMPLATES:-}" ]; then
        log "Installing e-invoice templates: ${INSTALL_EINVOICE_TEMPLATES}"

        local script_path="/usr/local/bin/download-einvoice-templates.sh"

        if [ ! -f "${script_path}" ]; then
            log "ERROR: E-invoice download script not found at ${script_path}"
            return 1
        fi

        cd /var/www/html
        "${script_path}" "${INSTALL_EINVOICE_TEMPLATES}"
    fi
}

# Main execution
wait_for_db
setup_config
configure_proxy_networks
install_einvoice_templates

log "Starting Apache..."
exec "$@"
