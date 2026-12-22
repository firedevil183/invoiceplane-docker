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
# InvoicePlane Docker

[![Docker Image Size](https://img.shields.io/docker/image-size/firedevil183/invoiceplane-docker/latest?label=image%20size)](https://hub.docker.com/r/firedevil183/invoiceplane-docker)
[![Docker Pulls](https://img.shields.io/docker/pulls/firedevil183/invoiceplane-docker)](https://hub.docker.com/r/firedevil183/invoiceplane-docker)
[![GitHub stars](https://img.shields.io/github/stars/firedevil183/invoiceplane-docker?style=social)](https://github.com/firedevil183/invoiceplane-docker/stargazers)

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Latest Release](https://img.shields.io/github/v/release/firedevil183/invoiceplane-docker)](https://github.com/firedevil183/invoiceplane-docker/releases)
[![Build Status](https://img.shields.io/github/actions/workflow/status/firedevil183/invoiceplane-docker/build-and-push.yml?branch=main)](https://github.com/firedevil183/invoiceplane-docker/actions)

Hardened, multi-architecture Docker image for **InvoicePlane** — a self-hosted, open-source invoicing solution with built-in e-invoice support (ZUGFeRD, Factur-X, UBL).

> **Note:** This image supports **InvoicePlane v1.x**. [InvoicePlane v2](https://github.com/InvoicePlane/InvoicePlane-v2) is a separate project currently in development.

**GitHub:** [https://github.com/firedevil183/invoiceplane-docker](https://github.com/firedevil183/invoiceplane-docker)

**Docker Hub:** [https://hub.docker.com/r/firedevil183/invoiceplane-docker](https://hub.docker.com/r/firedevil183/invoiceplane-docker)

## Tags

| Tag | Description |
|---|---|
| `latest` | Latest stable InvoicePlane release |
| `1.7.x` | Specific version tags (all stable releases ≥ 1.7.2) |
| `dev` | Development branch (bleeding edge) |

## Features

- All stable InvoicePlane releases ≥ 1.7.2 (automatically built)
- **E-Invoice Support:** ZUGFeRD, Factur-X, UBL, FacturaE, FatturaPA
- **Multi-architecture:** `linux/amd64` and `linux/arm64`
- **PHP 8.4** with Apache on Debian Trixie, OPcache enabled
- **Hardened runtime:** `read_only: true` root filesystem compatible, `ServerTokens Prod`, minimal capabilities
- **Reverse Proxy / Trusted Proxies** support via `mod_remoteip`
- **Automatic configuration** of `ipconfig.php` and `database.php` via environment variables

## Quick Start

### 1. Prepare the project directory

```bash
mkdir -p data/uploads data/logs data/storage
touch data/ipconfig.php
