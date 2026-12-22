# InvoicePlane Docker

[![Docker Image Size](https://img.shields.io/docker/image-size/firedevil183/invoiceplane-docker/latest?label=image%20size)](https://hub.docker.com/r/firedevil183/invoiceplane-docker)
[![Docker Pulls](https://img.shields.io/docker/pulls/firedevil183/invoiceplane-docker)](https://hub.docker.com/r/firedevil183/invoiceplane-docker)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Latest InvoicePlane](https://img.shields.io/github/v/release/InvoicePlane/InvoicePlane?label=InvoicePlane)](https://github.com/InvoicePlane/InvoicePlane/releases)
[![Build Status](https://github.com/firedevil183de/invoiceplane-docker/actions/workflows/docker-build.yml/badge.svg)](https://github.com/firedevil183de/invoiceplane-docker/actions/workflows/docker-build.yml)
[![Security Scan](https://github.com/firedevil183de/invoiceplane-docker/actions/workflows/security-scan.yml/badge.svg)](https://github.com/firedevil183de/invoiceplane-docker/actions/workflows/security-scan.yml)
[![Buy Me A Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-ffdd00?logo=buy-me-a-coffee&logoColor=black)](https://www.buymeacoffee.com/firedevil183)

Hardened, multi-architecture Docker image for InvoicePlane — self-hosted open source invoicing with e-invoice support (ZUGFeRD, Factur-X, UBL).

> **Note:** This image is for InvoicePlane v1.x. [InvoicePlane v2](https://github.com/InvoicePlane/InvoicePlane-v2) is a separate project currently in development.

**GitHub:** [https://github.com/firedevil183de/invoiceplane-docker](https://github.com/firedevil183de/invoiceplane-docker)  
**Docker Hub:** [https://hub.docker.com/r/firedevil183/invoiceplane-docker](https://hub.docker.com/r/firedevil183/invoiceplane-docker)

**Tags:**
- `latest` - Latest stable InvoicePlane release
- `1.7.x` - Specific version tags (all stable releases >= 1.7.2)
- `dev` - Development branch (bleeding edge)

## Features

- All stable InvoicePlane releases >= 1.7.2 (automatically built & scanned)
- E-Invoice Support (ZUGFeRD, Factur-X, UBL, FacturaE, FatturaPA)
- Multi-architecture: `linux/amd64` and `linux/arm64`
- PHP 8.4 with Apache on Debian Trixie, OPcache enabled
- Hardened runtime: `read_only: true` root filesystem compatible, `cap_drop: [ALL]`, `ServerTokens Prod`, minimal capabilities
- Reverse Proxy / Trusted Proxies Support (`mod_remoteip`)
- Automatic `ipconfig.php` & `database.php` configuration via environment variables

## Quick Start

1. **Prepare configuration and persistent directories:**

```bash
cp .env.example .env
mkdir -p data/uploads data/logs data/storage && touch data/ipconfig.php && sudo chown -R 33:33 data
```

2. **Adjust `.env`:** Set strong database passwords (`DB_PASSWORD`, `DB_ROOT_PASSWORD`) and your `IP_URL`.

3. **Start the containers:**

```bash
docker compose up -d
```

Access InvoicePlane at `http://localhost:8080` (or your configured `IP_URL`) and follow the setup wizard.

> **Note:** After completing the setup wizard, the container will automatically set `DISABLE_SETUP=true` for security on the next restart. To manually re-enable the setup wizard, set `DISABLE_SETUP=false` in your `.env`.

## Environment Variables

All available variables are documented in [`.env.example`](.env.example).

### Docker / Network & PHP Settings

- `APP_PORT` - Host port mapped to container port 80 (default: `8080`)
- `TZ` - Timezone (default: `UTC`, example in `.env.example`: `Europe/Berlin`)
- `PHP_MEMORY_LIMIT` - PHP memory limit (default: `256M`)
- `PHP_UPLOAD_MAX_FILESIZE` - Maximum upload file size (default: `32M`)
- `PHP_POST_MAX_SIZE` - Maximum POST size (default: `32M`)
- `PHP_MAX_EXECUTION_TIME` - Maximum execution time in seconds (default: `120`)

### Proxy Settings

- `PROXY_NETWORKS` - Space-separated list of trusted proxy IP ranges (CIDR) for `X-Forwarded-For` and `X-Forwarded-Proto` headers (e.g. `"172.16.0.0/12 10.0.0.0/8"`)

### InvoicePlane Configuration

**Application Settings:**
- `IP_URL` - Base URL for InvoicePlane (e.g. `https://example.com`) - **Required for correct redirects**
- `ENABLE_DEBUG` - Enable debug logging (default: `false`)
- `CI_ENV` - Environment mode: `production` or `development` (default: `production`)
- `DISABLE_SETUP` - Disable setup wizard for security (default: `false`)
- `REMOVE_INDEXPHP` - Remove `index.php` from URLs (default: `true`)

**Database Settings:**
> **Note:** These are only set in `ipconfig.php` if empty (setup wizard values take precedence). Set `FORCE_CONFIG_UPDATE=true` to force regeneration of `database.php`.
- `DB_NAME` / `IP_DB_DATABASE` - Database name (default: `invoiceplane`)
- `DB_USER` / `IP_DB_USERNAME` - Database username (default: `invoiceplane`)
- `DB_PASSWORD` / `IP_DB_PASSWORD` - Database password
- `DB_ROOT_PASSWORD` - MariaDB root password
- `IP_DB_HOSTNAME` - Database hostname (default: `db` in Docker Compose)
- `IP_DB_PORT` - Database port (default: `3306`)
- `IP_DB_PREFIX` - Table prefix (default: `ip_`)
- `FORCE_CONFIG_UPDATE` - Force overwrite `database.php` on container start (default: `false`)

**Security Settings:**
- `X_FRAME_OPTIONS` - `X-Frame-Options` header (default: `SAMEORIGIN`)
- `ENABLE_X_CONTENT_TYPE_OPTIONS` - Enable `X-Content-Type-Options` header (default: `true`)
- `SESS_REGENERATE_DESTROY` - Destroy session on regeneration (default: `false`)

**Session Settings:**
- `SESS_EXPIRATION` - Session expiration in seconds, `0` for browser close (default: `864000` = 10 days)
- `SESS_MATCH_IP` - Match session to IP address (default: `true`)

**Calculation & Feature Flags:**
- `LEGACY_CALCULATION` - Use legacy tax calculation (default: `true`)
- `ENABLE_INVOICE_DELETION` - Allow invoice deletion (default: `false`)
- `DISABLE_READ_ONLY` - Disable read-only mode for invoices (default: `false`)

**Swiss Medical (Sumex):**
- `SUMEX_SETTINGS` - Enable Sumex customizations (default: `false`)
- `SUMEX_URL` - Sumex PDF generation URL

**E-Invoice Templates:**
- `INSTALL_EINVOICE_TEMPLATES` - Comma-separated list of e-invoice templates to install on startup (e.g. `"zugferd-extended,facturx"`)

## Volumes

- `/var/www/html/ipconfig.php` - Persistent configuration & encryption key file
- `/var/www/html/uploads` - Uploaded files & generated PDFs
- `/var/www/html/application/logs` - Application logs
- `/var/www/html/storage` - Sessions & temporary framework files (required when running with `read_only: true`)

## E-Invoice Support

InvoicePlane supports various e-invoice formats (ZUGFeRD, Factur-X, UBL, FacturaE, FatturaPA). Templates can be installed automatically via environment variable or manually using the included script.

### Automatic Installation (via Environment Variable)

Set the `INSTALL_EINVOICE_TEMPLATES` environment variable in your `.env` with a comma-separated list of template IDs:

```env
INSTALL_EINVOICE_TEMPLATES=zugferd-extended,facturx
```

**Available template IDs:**
- `facturxv10`, `facturx` - Factur-X v1.0 (French)
- `ublexamv20`, `ubl` - UBL 2.0 Example (Universal)
- `zugferdv23extended`, `zugferd-extended` - ZUGFeRD v2.3 Extended (German)
- `zugferdv23basic`, `zugferd-basic` - ZUGFeRD v2.3 Basic (German)
- `zugferdv23basicwl`, `zugferd-basicwl` - ZUGFeRD v2.3 Basic WL (German)
- `facturaev32`, `facturae` - FacturaE v3.2 (Spanish)
- `fatturapav12`, `fatturapa` - FatturaPA v1.2 (Italian)

### Manual Installation (Interactive Script)

You can also install templates manually using the interactive script:

```bash
docker exec -it invoiceplane download-einvoice-templates.sh
```

## Maintenance & Operations

### Viewing Logs

Inspect InvoicePlane, PHP, or Apache logs directly inside the container:

```bash
docker exec -it invoiceplane logs              # Last 50 lines of InvoicePlane application log
docker exec -it invoiceplane logs -f           # Follow InvoicePlane application log
docker exec -it invoiceplane logs -n 100 -p    # Last 100 lines of PHP error log
docker exec -it invoiceplane logs -a -f        # Follow Apache error log
```

### Database Backups

A helper script is included under `scripts/backup.sh` to create compressed MariaDB dumps (automatically keeping the last 7 backups):

```bash
chmod +x scripts/backup.sh
./scripts/backup.sh
```

> **Tip:** Remember to also back up `./data/ipconfig.php` (contains your encryption key) and `./data/uploads/` regularly.

### Local Development / Debugging

To override production settings locally without modifying `docker-compose.yml`:

```bash
cp docker-compose.override.yml.example docker-compose.override.yml
docker compose up -d
```

## Docker Image Tags

Available on both [Docker Hub](https://hub.docker.com/r/firedevil183/invoiceplane-docker) and [GitHub Container Registry](https://github.com/firedevil183de/invoiceplane-docker/pkgs/container/invoiceplane-docker):

<!-- TAGS_START -->

| Tag | Description |
|-----|-------------|
| `latest` | Latest stable release |
| `1.7.2` | Specific versions |
| `dev` | Development branch |
<!-- TAGS_END -->

```bash
docker pull firedevil183de/invoiceplane-docker:latest
docker pull firedevil183de/invoiceplane-docker:dev
```

## Support

If this project saves you time in your homelab or business setup, consider supporting its ongoing maintenance and development:

[![Buy Me A Coffee](https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png)](https://www.buymeacoffee.com/firedevil183)
