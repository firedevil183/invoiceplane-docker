FROM php:8.4-apache

LABEL maintainer="firedevil183"
LABEL description="Hardened InvoicePlane Docker image with e-invoice support"

# Avoid interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies and PHP extensions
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
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j$(nproc) gd \
    && docker-php-ext-install mbstring exif pcntl bcmath zip pdo pdo_mysql pdo_pgsql pdo_sqlint

# Install ZUGFeRD / e-invoice dependencies
RUN curl -fsSL https://packages.invoice21.de/gpg.key | gpg --dearmor -o /usr/share/keyrings/invoice21.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/invoice21.gpg] https://packages.invoice21.de/deb stable main" > /etc/apt/sources.list.d/invoice21.list \
    && apt-get update && apt-get install -y --no-install-recommends \
        zugferdview \
        facturx-tools \
    && rm -rf /var/lib/apt/lists/*

# Enable Apache modules
RUN a2enmod remoteip rewrite headers expires

# Set Apache to production mode
RUN sed -i 's/ServerTokens Full/ServerTokens Prod/' /etc/apache2/conf-available/fullversion.conf \
    && a2disconf fullversion

# Configure OPcache
RUN docker-php-ext-install opcache \
    && cat > /usr/local/etc/php/conf.d/opcache-recommended.ini <<'EOF'
opcache.enable=1
opcache.memory_consumption=128
opcache.max_accelerated_files=10000
opcache.revalidate_freq=60
opcache.validate_timestamps=1
EOF

# Create healthcheck script
COPY <<'EOF' /var/www/html/healthcheck.sh
#!/usr/bin/env bash
set -euo pipefail

URL="${IP_URL:-http://localhost:8080}"

if curl -sf --max-time 5 "$URL" > /dev/null; then
  exit 0
else
  exit 1
fi
EOF

RUN chmod +x /var/www/html/healthcheck.sh

# Set ownership
RUN chown -R www-data:www-data /var/www/html

# Expose port
EXPOSE 80

# Healthcheck
HEALTHCHECK --interval=30s --timeout=5s --retries=3 --start-period=30s \
    CMD /bin/bash /var/www/html/healthcheck.sh

# Start Apache
CMD ["apache2-foreground"]
