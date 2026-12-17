FROM php:8.4-apache-bookworm

LABEL maintainer="Sebastian Mayer <mayer.sebastian@firedevil.de>" \
      org.opencontainers.image.title="InvoicePlane" \
      org.opencontainers.image.description="Self-hosted open source invoicing application" \
      org.opencontainers.image.url="https://invoiceplane.com" \
      org.opencontainers.image.source="https://github.com" \
      org.opencontainers.image.vendor="Firedevil183"

# Build arguments (pinned to latest stable v1.7.2 with official SHA-256 checksum)
ARG INVOICEPLANE_VERSION="1.7.2"
ARG INVOICEPLANE_SHA256="5d70ca0c437e9a35bdadddb4bb98dc89f5cc19527d1dad214579db7d6292f2b8"
ARG DEBIAN_FRONTEND=noninteractive

# Environment variables
ENV TZ=UTC \
    PHP_MEMORY_LIMIT=256M \
    PHP_UPLOAD_MAX_FILESIZE=32M \
    PHP_POST_MAX_SIZE=32M \
    PHP_MAX_EXECUTION_TIME=300 \
    APACHE_RUN_USER=www-data \
    APACHE_RUN_GROUP=www-data \
    APACHE_LOG_DIR=/var/log/apache2 \
    APACHE_DOCUMENT_ROOT=/var/www/html \
    PROXY_NETWORKS="172.16.0.0/12 10.0.0.0/8"

# Update OS packages (patch base image CVEs) and install PHP extensions
RUN apt-get update && apt-get upgrade -y --no-install-recommends \
    && apt-get install -y --no-install-recommends \
    bash \
    ca-certificates \
    curl \
    libfreetype6-dev \
    libicu-dev \
    libjpeg62-turbo-dev \
    libpng-dev \
    libxml2-dev \
    libxslt1-dev \
    libzip-dev \
    mariadb-client \
    supervisor \
    tzdata \
    unzip \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j$(nproc) \
        bcmath \
        exif \
        gd \
        intl \
        mysqli \
        opcache \
        pdo_mysql \
        soap \
        xml \
        xsl \
        zip \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Enable required Apache modules
RUN a2enmod rewrite headers expires deflate mime remoteip

# Configure PHP (hardened settings & deprecation noise suppression for PHP 8.4)
RUN { \
    echo 'memory_limit = ${PHP_MEMORY_LIMIT}'; \
    echo 'upload_max_filesize = ${PHP_UPLOAD_MAX_FILESIZE}'; \
    echo 'post_max_size = ${PHP_POST_MAX_SIZE}'; \
    echo 'max_execution_time = ${PHP_MAX_EXECUTION_TIME}'; \
    echo 'date.timezone = ${TZ}'; \
    echo 'expose_php = Off'; \
    echo 'display_errors = Off'; \
    echo 'log_errors = On'; \
    echo 'error_log = /var/log/apache2/php_errors.log'; \
    echo 'error_reporting = E_ALL & ~E_DEPRECATED & ~E_USER_DEPRECATED'; \
    echo 'opcache.enable = 1'; \
    echo 'opcache.memory_consumption = 128'; \
    echo 'opcache.interned_strings_buffer = 8'; \
    echo 'opcache.max_accelerated_files = 10000'; \
    echo 'opcache.revalidate_freq = 2'; \
    echo 'opcache.enable_cli = 0'; \
    } > /usr/local/etc/php/conf.d/invoiceplane.ini

# Harden Apache & configure VirtualHost
RUN { \
    echo 'ServerTokens Prod'; \
    echo 'ServerSignature Off'; \
    } > /etc/apache2/conf-available/security-hardening.conf \
    && a2enconf security-hardening \
    && { \
    echo '<VirtualHost *:80>'; \
    echo '    ServerAdmin webmaster@localhost'; \
    echo '    DocumentRoot ${APACHE_DOCUMENT_ROOT}'; \
    echo ''; \
    echo '    <Directory ${APACHE_DOCUMENT_ROOT}>'; \
    echo '        Options -Indexes +FollowSymLinks'; \
    echo '        AllowOverride All'; \
    echo '        Require all granted'; \
    echo '        DirectoryIndex index.php index.html'; \
    echo '    </Directory>'; \
    echo ''; \
    echo '    # Trust proxy headers (configured dynamically by entrypoint)'; \
    echo '    RemoteIPHeader X-Forwarded-For'; \
    echo ''; \
    echo '    # Security headers & XSS mitigation'; \
    echo '    Header always set X-Content-Type-Options "nosniff"'; \
    echo '    Header always set X-Frame-Options "SAMEORIGIN"'; \
    echo '    Header always set Referrer-Policy "strict-origin-when-cross-origin"'; \
    echo '    Header always set Permissions-Policy "geolocation=(), microphone=(), camera=()"'; \
    echo '    Header always set Content-Security-Policy "default-src '\''self'\''; script-src '\''self'\'' '\''unsafe-inline'\'' '\''unsafe-eval'\''; style-src '\''self'\'' '\''unsafe-inline'\''; img-src '\''self'\'' data:; font-src '\''self'\'' data:;"'; \
    echo ''; \
    echo '    # Logging'; \
    echo '    ErrorLog ${APACHE_LOG_DIR}/error.log'; \
    echo '    CustomLog ${APACHE_LOG_DIR}/access.log combined'; \
    echo ''; \
    echo '    # Compression'; \
    echo '    <IfModule mod_deflate.c>'; \
    echo '        AddOutputFilterByType DEFLATE text/html text/plain text/xml text/css text/javascript application/javascript application/json'; \
    echo '    </IfModule>'; \
    echo '</VirtualHost>'; \
    } > /etc/apache2/sites-available/000-default.conf

# Download, verify checksum, and install InvoicePlane safely (preserving dotfiles like .htaccess)
WORKDIR /tmp
RUN set -e; \
    VERSION="${INVOICEPLANE_VERSION}"; \
    if [ "$VERSION" = "development" ]; then \
        curl -fsSL "https://github.com" -o invoiceplane.zip; \
    else \
        curl -fsSL "https://github.com{VERSION}/v${VERSION}.zip" -o invoiceplane.zip; \
        if [ -n "${INVOICEPLANE_SHA256}" ]; then \
            echo "${INVOICEPLANE_SHA256}  invoiceplane.zip" | sha256sum -c -; \
        fi; \
    fi \
    && unzip -q invoiceplane.zip -d /tmp/invoiceplane \
    && rm invoiceplane.zip \
    && bash -c 'shopt -s dotglob && if [ -d /tmp/invoiceplane/ip ]; then mv /tmp/invoiceplane/ip/* /var/www/html/; elif [ $(ls -1 /tmp/invoiceplane | wc -l) -eq 1 ]; then mv /tmp/invoiceplane/*/* /var/www/html/; else mv /tmp/invoiceplane/* /var/www/html/; fi' \
    && rm -rf /tmp/invoiceplane \
    && echo "$VERSION" > /var/www/html/.invoiceplane-version

# Create necessary directories and set permissions
RUN mkdir -p /var/www/html/uploads/archive \
    /var/www/html/uploads/customer_files \
    /var/www/html/uploads/temp \
    /var/www/html/application/logs \
    && chown -R www-data:www-data /var/www/html \
    && find /var/www/html -type d -exec chmod 755 {} \; \
    && find /var/www/html -type f -exec chmod 644 {} \;

# Copy entrypoint script and utility scripts
COPY docker-entrypoint.sh /usr/local/bin/
COPY scripts/download-einvoice-templates.sh /usr/local/bin/
COPY scripts/view-logs.sh /usr/local/bin/logs
RUN chmod +x /usr/local/bin/docker-entrypoint.sh /usr/local/bin/download-einvoice-templates.sh /usr/local/bin/logs

# Create volumes for persistent data
VOLUME ["/var/www/html/uploads", "/var/www/html/application/logs"]

WORKDIR /var/www/html

EXPOSE 80

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD curl -fs http://localhost/favicon.ico > /dev/null || exit 1

ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["apache2-foreground"]
