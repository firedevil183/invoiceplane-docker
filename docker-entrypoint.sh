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
    if [ -n "${DB_HOST:-}" ] && [ -n "${DB_PORT:-}" ]; then
        log "Waiting for database at ${DB_HOST}:${DB_PORT}..."
        local timeout=60
        while ! mysqladmin ping -h"${DB_HOST}" -P"${DB_PORT}" --skip-ssl --silent >/dev/null 2>&1; do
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

# Helper function to safely update any key in ipconfig.php
update_ipconfig_key() {
    local file="$1"
    local key="$2"
    local raw_value="$3"
    local safe_value
    safe_value=$(escape_sed "${raw_value}")
    sed -i "s|^${key}=.*|${key}=${safe_value}|" "${file}"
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

    # Create ipconfig.php if it doesn't exist
    if [ ! -f "${ip_config}" ]; then
        log "Creating ipconfig.php..."
        if [ -f "/var/www/html/ipconfig.php.example" ]; then
            cp /var/www/html/ipconfig.php.example "${ip_config}"
            chown www-data:www-data "${ip_config}"
            chmod 640 "${ip_config}"
            log "ipconfig.php created from example"
        else
            log "WARNING: ipconfig.php.example not found"
        fi
    fi

    # Configure ipconfig.php values from environment variables
    if [ -f "${ip_config}" ]; then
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

        chown www-data:www-data "${ip_config}"
        chmod 640 "${ip_config}"
        log "ipconfig.php configuration complete"
    fi

    # Configure proxy headers support in CodeIgniter
    if [ -f "${config_config}" ]; then
        log "Configuring proxy header support..."
        if ! grep -q "proxy_ips" "${config_config}"; then
            sed -i "/\$config\['index_page'\]/a \$config['proxy_ips'] = '';" "${config_config}"
        fi
        log "Proxy configuration updated"
    fi

    # Create database.php safely with escaped PHP strings
    if [ ! -f "${db_config}" ] || [ "${FORCE_CONFIG_UPDATE:-false}" = "true" ]; then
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
            chown www-data:www-data "${db_config}"
            chmod 640 "${db_config}"
            log "Database configuration created successfully"
        else
            log "WARNING: Database environment variables not set. Please configure manually."
        fi
    else
        log "Database configuration already exists. Skipping setup."
    fi
}

# Function to configure proxy networks with CIDR validation
configure_proxy_networks() {
    local apache_conf="/etc/apache2/sites-available/000-default.conf"
    local https_conf="/etc/apache2/conf-available/https-detection.conf"

    if [ -n "${PROXY_NETWORKS:-}" ]; then
        log "Configuring trusted proxy networks: ${PROXY_NETWORKS}"

        sed -i '/RemoteIPInternalProxy/d' "${apache_conf}"
        local if_condition=""

        for network in ${PROXY_NETWORKS}; do
            # Validate IPv4/IPv6 IP or CIDR format to prevent Apache config injection
            if [[ ! "${network}" =~ ^[0-9a-fA-F:.]+(/[0-9]{1,3})?$ ]]; then
                log "WARNING: Skipping invalid PROXY_NETWORKS entry: ${network}"
                continue
            fi

            log "  Adding trusted proxy network: ${network}"
            sed -i "/RemoteIPHeader X-Forwarded-For/a \    RemoteIPInternalProxy ${network}" "${apache_conf}"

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
            a2enconf https-detection > /dev/null 2>&1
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

        IFS=',' read -ra TEMPLATES <<< "${INSTALL_EINVOICE_TEMPLATES}"

        for template_id in "${TEMPLATES[@]}"; do
            template_id=$(echo "${template_id}" | xargs)
            log "  Installing template: ${template_id}"