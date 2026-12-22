FROM php:8.4-apache

LABEL maintainer="firedevil183"
LABEL description="Hardened InvoicePlane Docker image with e-invoice support"

# Build arguments passed from GitHub Actions
ARG INVOICEPLANE_VERSION=1.7.2
ARG INVOICEPLANE_SHA256=""

# Use bash with pipefail for all RUN instructions
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Avoid interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies, MySQL client (for mysqladmin ping) and PHP extensions
# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
        libpng-dev \
        libjpeg-dev \
        libfreetype6-dev \
        libonig-dev \
        libxml2-dev \
        libzip-dev \
        unzip \
        curl \
        gnupg \
        sqlite3 \
        libsqlite3-dev \
        libpq-dev \
        lsb-release \
        default-mysql-client \
    && rm -rf /var/lib/apt/lists/* \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install "-j$(nproc)" gd \
    && docker-php-ext-install mbstring exif pcntl bcmath zip pdo pdo_mysql pdo_pgsql pdo_sqlite opcache

# Install ZUGFeRD / e-invoice dependencies
# hadolint ignore=DL3008
RUN curl -fsSL https://invoice21.de | gpg --dearmor -o /usr/share/keyrings/invoice21.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/invoice21.gpg] https://invoice21.de stable main" > /etc/apt/sources.list.d/invoice21.list \
    && apt-get update && apt-get install -y --no-install-recommends \
        zugferdview \
        facturx-tools \
    && rm -rf /var/lib/apt/lists/*

# Enable Apache modules, harden server signature & include runtime proxy configs from /tmp (for read_only: true)
RUN a2enmod remoteip rewrite headers expires \
    && sed -i 's/ServerTokens Full/ServerTokens Prod/' /etc/apache2/conf-available/security.conf \
    && sed -i 's/ServerSignature On/ServerSignature Off/' /etc/apache2/conf-available/security.conf \
    && touch /tmp/apache-remoteip.conf /tmp/https-detection.conf \
    && printf 'RemoteIPHeader X-Forwarded-For\nIncludeOptional /tmp/apache-remoteip.conf\nIncludeOptional /tmp/https-detection.conf\n' > /etc/apache2/conf-available/remoteip-custom.conf \
    && a2enconf remoteip-custom

# Configure PHP & OPcache (configurable via environment variables)
RUN { \
        echo "memory_limit = \${PHP_MEMORY_LIMIT:-256M}"; \
        echo "upload_max_filesize = \${PHP_UPLOAD_MAX_FILESIZE:-32M}"; \
        echo "post_max_size = \${PHP_POST_MAX_SIZE:-32M}"; \
        echo "max_execution_time = \${PHP_MAX_EXECUTION_TIME:-120}"; \
        echo "log_errors = On"; \
        echo "error_log = /var/log/apache2/php_errors.log"; \
    } > /usr/local/etc/php/conf.d/invoiceplane-custom.ini \
    && { \
        echo "opcache.enable=1"; \
        echo "opcache.memory_consumption=128"; \
        echo "opcache.max_accelerated_files=10000"; \
        echo "opcache.revalidate_freq=60"; \
        echo "opcache.validate_timestamps=1"; \
    } > /usr/local/etc/php/conf.d/opcache-recommended.ini

# Download, verify (if SHA256 is provided) and extract InvoicePlane
RUN curl -fsSL -o /tmp/invoiceplane.zip \
        "https://github.com{INVOICEPLANE_VERSION}/v${INVOICEPLANE_VERSION}.zip" \
    && if [ -n "${INVOICEPLANE_SHA256}" ]; then \
        echo "${INVOICEPLANE_SHA256}  /tmp/invoiceplane.zip" | sha256sum -c -; \
    fi \
    && unzip -q /tmp/invoiceplane.zip -d /tmp/ip-extract \
    && rm -rf /var/www/html/* \
    && if [ -d "/tmp/ip-extract/ip" ]; then \
        cp -a /tmp/ip-extract/ip/. /var/www/html/; \
    else \
        cp -a /tmp/ip-extract/. /var/www/html/; \
    fi \
    && rm -rf /tmp/invoiceplane.zip /tmp/ip-extract \
    && chown -R www-data:www-data /var/www/html

# Copy helper scripts from repository
COPY --chmod=755 docker-entrypoint.sh /usr/local/bin/entrypoint.sh
COPY --chmod=755 scripts/download-einvoice-templates.sh /usr/local/bin/download-einvoice-templates.sh

# Create log viewer helper documented in README (`docker exec -it invoiceplane logs [-p|-a]`)
COPY --chmod=755 <<'EOF' /usr/local/bin/logs
#!/usr/bin/env bash
set -euo pipefail

case "${1:-}" in
  -p|--php)
    tail -n 100 -f /var/log/apache2/php_errors.log
    ;;
  -a|--apache)
    tail -n 100 -f /var/log/apache2/error.log
    ;;
  *)
    tail -n 100 -f /var/www/html/application/logs/log-*.php 2>/dev/null || echo "No InvoicePlane log files found yet."
    ;;
esac
EOF

# Create healthcheck script outside web root
COPY --chmod=755 <<'EOF' /usr/local/bin/healthcheck.sh
#!/usr/bin/env bash
set -euo pipefail

URL="${HEALTHCHECK_URL:-http://localhost:80}"

if curl -sf --max-time 5 "$URL" > /dev/null; then
  exit 0
else
  exit 1
fi
EOF

# Expose HTTP port
EXPOSE 80

# Healthcheck
HEALTHCHECK --interval=30s --timeout=5s --retries=3 --start-period=30s \
    CMD ["/usr/local/bin/healthcheck.sh"]

# Start via entrypoint
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["apache2-foreground"]
FROM php:8.4-apache

LABEL maintainer="firedevil183"
LABEL description="Hardened InvoicePlane Docker image with e-invoice support"

# Use bash with pipefail for all RUN instructions
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Avoid interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies and PHP extensions
# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
        libpng-dev \
        libjpeg-dev \
        libfreetype6-dev \
        libonig-dev \
        libxml2-dev \
        libzip-dev \
        unzip \
        curl \
        gnupg \
        sqlite3 \
        libsqlite3-dev \
        libpq-dev \
        lsb-release \
    && rm -rf /var/lib/apt/lists/* \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install "-j$(nproc)" gd \
    && docker-php-ext-install mbstring exif pcntl bcmath zip pdo pdo_mysql pdo_pgsql pdo_sqlite

# Install ZUGFeRD / e-invoice dependencies
# hadolint ignore=DL3008
RUN curl -fsSL https://packages.invoice21.de/gpg.key | gpg --dearmor -o /usr/share/keyrings/invoice21.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/invoice21.gpg] https://packages.invoice21.de/deb stable main" > /etc/apt/sources.list.d/invoice21.list \
    && apt-get update && apt-get install -y --no-install-recommends \
        zugferdview \
        facturx-tools \
    && rm -rf /var/lib/apt/lists/*

# Enable Apache modules & set production mode
RUN a2enmod remoteip rewrite headers expires \
    && sed -i 's/ServerTokens Full/ServerTokens Prod/' /etc/apache2/conf-available/security.conf \
    && sed -i 's/ServerSignature On/ServerSignature Off/' /etc/apache2/conf-available/security.conf

# Configure OPcache
RUN docker-php-ext-install opcache \
    && cat > /usr/local/etc/php/conf.d/opcache-recommended.ini <<'EOF'
opcache.enable=1
opcache.memory_consumption=128
opcache.max_accelerated_files=10000
opcache.revalidate_freq=60
opcache.validate_timestamps=1
EOF

# Create healthcheck script with proper permissions
COPY --chmod=755 --chown=www-data:www-data <<'EOF' /usr/local/bin/healthcheck.sh
#!/usr/bin/env bash
set -euo pipefail

URL="${HEALTHCHECK_URL:-http://localhost:80}"

if curl -sf --max-time 5 "$URL" > /dev/null; then
  exit 0
else
  exit 1
fi
EOF

# Set ownership of web root
RUN chown -R www-data:www-data /var/www/html

# Expose port
EXPOSE 80

# Healthcheck
HEALTHCHECK --interval=30s --timeout=5s --retries=3 --start-period=30s \
    CMD ["/usr/local/bin/healthcheck.sh"]

# Start Apache
CMD ["apache2-foreground"]
