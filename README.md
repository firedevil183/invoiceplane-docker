# InvoicePlane Docker

[![Docker Image Size](https://shields.io)](https://hub.docker.com/r/firedevil183/invoiceplane-docker)
[![Docker Pulls](https://shields.io)](https://hub.docker.com/r/firedevil183/invoiceplane-docker)
[![License: MIT](https://shields.io)](https://opensource.org)
[![Latest InvoicePlane](https://shields.io)](https://github.com)
[![Build Status](https://github.com)](https://github.com)
[![Security Scan](https://github.com)](https://github.com)

Hardened, multi-architecture Docker image for InvoicePlane — self-hosted open source invoicing with e-invoice support (ZUGFeRD, Factur-X, UBL).

> **Note:** This image is for InvoicePlane v1.x. [InvoicePlane v2](https://github.com) is a separate project currently in development.

**GitHub:** [https://github.com](https://github.com)  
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
