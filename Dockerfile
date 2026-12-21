FROM php:8.4-apache

ARG INVOICEPLANE_VERSION=""
ARG INVOICEPLANE_SHA256=""

ENV DEBIAN_FRONTEND=noninteractive

# 1. Systempakete (inkl. mariadb-client für mysqladmin in docker-entrypoint.sh) & PHP-Extensions
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        curl \
        unzip \
        git \
        mariadb-client \
        libfreetype6-dev \
        libjpeg62-turbo-dev \
        libpng-dev \
        libwebp-dev \
        libicu-dev \
        libzip-dev \
        libxml2-dev \
        libonig-dev \
    ; \
    docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp; \
    docker-php-ext-install -j"$(nproc)" \
        bcmath \
        gd \
        intl \
        mbstring \
        mysqli \
        opcache \
        pdo_mysql \
        xml \
        zip \
    ; \
    a2enmod rewrite headers remoteip; \
    rm -rf /var/lib/apt/lists/*

# 2. Apache VirtualHost für RemoteIPHeader, AllowOverride All (.htaccess) & minimale Server-Header
RUN sed -i '/DocumentRoot \/var\/www\/html/a \    RemoteIPHeader X-Forwarded-For\n    IncludeOptional /tmp/apache-remoteip.conf' /etc/apache2/sites-available/000-default.conf \
    && sed -i '/<Directory \/var\/www\/>/,/<\/Directory>/ s/AllowOverride None/AllowOverride All/' /etc/apache2/apache2.conf \
    && echo "IncludeOptional /tmp/https-detection.conf" >> /etc/apache2/apache2.conf \
    && echo "ServerTokens Prod" >> /etc/apache2/conf-available/security.conf \
    && echo "ServerSignature Off" >> /etc/apache2/conf-available/security.conf

# 3. PHP-Produktionskonfiguration inkl. OPcache & separatem PHP-Error-Log
RUN { \
        echo "upload_max_filesize = 32M"; \
        echo "post_max_size = 32M"; \
        echo "memory_limit = 256M"; \
        echo "max_execution_time = 120"; \
        echo "expose_php = Off"; \
        echo "log_errors = On"; \
        echo "error_log = /var/log/apache2/php_errors.log"; \
        echo "opcache.enable = 1"; \
        echo "opcache.memory_consumption = 128"; \
        echo "opcache.interned_strings_buffer = 16"; \
        echo "opcache.max_accelerated_files = 10000"; \
        echo "opcache.revalidate_freq = 60"; \
        echo "opcache.validate_timestamps = 1"; \
    } > /usr/local/etc/php/conf.d/invoiceplane.ini \
    && touch /var/log/apache2/php_errors.log \
    && chown www-data:www-data /var/log/apache2/php_errors.log

# Composer-Binary aus dem offiziellen Docker-Image bereitstellen
COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer

# 4. InvoicePlane herunterladen, SHA-256 prüfen, (bei development) bauen & Build-Tools entfernen
RUN set -eux; \
    rm -rf /var/www/html/* /var/www/html/.[!.]*; \
    GH_HOST="https://github.com"; \
    GH_PATH="InvoicePlane/InvoicePlane"; \
    GH_REPO="${GH_HOST}/${GH_PATH}"; \
    if [ "$INVOICEPLANE_VERSION" = "development" ]; then \
        curl -fsSL "${GH_REPO}/archive/refs/heads/develop.zip" -o /tmp/ip.zip; \
        unzip -q /tmp/ip.zip -d /tmp/ip_extract; \
        cp -a /tmp/ip_extract/InvoicePlane-develop/. /var/www/html/; \
        apt-get update && apt-get install -y --no-install-recommends nodejs npm; \
        npm install -g yarn; \
        cd /var/www/html; \
        composer install --no-dev --optimize-autoloader --no-interaction; \
        yarn install --frozen-lockfile && yarn build; \
        rm -rf node_modules; \
        apt-get purge -y --auto-remove nodejs npm; \
    else \
        if [ -z "$INVOICEPLANE_VERSION" ]; then \
            echo "ERROR: INVOICEPLANE_VERSION build-arg must be set"; \
            exit 1; \
        fi; \
        curl -fsSL "${GH_REPO}/releases/download/v${INVOICEPLANE_VERSION}/v${INVOICEPLANE_VERSION}.zip" -o /tmp/ip.zip; \
        if [ -n "$INVOICEPLANE_SHA256" ]; then \
            echo "${INVOICEPLANE_SHA256}  /tmp/ip.zip" | sha256sum -c -; \
        else \
            echo "WARNING: Building without SHA256 verification"; \
        fi; \
        unzip -q /tmp/ip.zip -d /tmp/ip_extract; \
        if [ -f /tmp/ip_extract/index.php ]; then \
            cp -a /tmp/ip_extract/. /var/www/html/; \
        else \
            SUBDIR=$(find /tmp/ip_extract -mindepth 1 -maxdepth 1 -type d | head -n 1); \
            cp -a "${SUBDIR}/." /var/www/html/; \
        fi; \
    fi; \
    if [ ! -f /var/www/html/.htaccess ] && [ -f /var/www/html/htaccess ]; then \
        cp /var/www/html/htaccess /var/www/html/.htaccess; \
    fi; \
    rm -rf /tmp/ip.zip /tmp/ip_extract /usr/local/bin/composer; \
    apt-get purge -y --auto-remove git unzip; \
    rm -rf /var/lib/apt/lists/*; \
    mkdir -p /var/www/html/storage/framework/sessions /var/www/html/storage/temp; \
    chown -R www-data:www-data /var/www/html

# 5. Entrypoint & Hilfsskripte aus deinem Repository kopieren
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
COPY scripts/ /usr/local/bin/
RUN chmod +x /usr/local/bin/docker-entrypoint.sh /usr/local/bin/*.sh /usr/local/bin/logs 2>/dev/null || chmod +x /usr/local/bin/docker-entrypoint.sh

WORKDIR /var/www/html
EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD curl -fsS http://localhost/ > /dev/null || exit 1

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["apache2-foreground"]
