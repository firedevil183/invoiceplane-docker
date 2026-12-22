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
