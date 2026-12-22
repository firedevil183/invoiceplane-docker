# InvoicePlane Docker

Hardened, multi-architecture Docker image for **InvoicePlane v1.x** — self-hosted open-source invoicing with built-in e-invoice support (ZUGFeRD, Factur-X, UBL, FacturaE, FatturaPA).

> **Note:** This image packages **InvoicePlane v1.x**. [InvoicePlane v2](https://github.com/InvoicePlane/InvoicePlane-v2) is a separate project currently in development.

- **Source & Documentation:** [github.com/firedevil183de/invoiceplane-docker](https://github.com/firedevil183de/invoiceplane-docker)
- **GitHub Container Registry:** `ghcr.io/firedevil183/invoiceplane-docker`

---

## Supported Tags & Architectures

- **Architectures:** `linux/amd64`, `linux/arm64`
- **Base Image:** `php:8.4-apache` (Debian Trixie with OPcache enabled)

| Tag | Description |
| :--- | :--- |
| `latest` | Latest stable InvoicePlane v1 release |
| `1.7.x` | Specific release versions (all stable releases `>= 1.7.2`) |
| `dev` | Development branch (bleeding edge) |

---

## Key Features

- **Automated Multi-Arch Builds & Security Scans:** Automatically built for `amd64`/`arm64` and scanned with Hadolint & Trivy.
- **Hardened Runtime:** Compatible with `read_only: true` root filesystems, `cap_drop: [ALL]`, and `ServerTokens Prod`.
- **E-Invoice Ready:** Automated or interactive installation of ZUGFeRD, Factur-X, UBL, FacturaE, and FatturaPA templates.
- **Reverse Proxy Support:** Built-in `mod_remoteip` with CIDR-validated `PROXY_NETWORKS` and `X-Forwarded-Proto` HTTPS detection.
- **Zero-Touch Configuration:** Automatically generates and updates `ipconfig.php` and `database.php` from environment variables.

---

## Quick Start (Docker Compose)

1. **Download `docker-compose.yml` and `.env.example` from the [GitHub Repository](https://github.com/firedevil183de/invoiceplane-docker):**

```bash
curl -fsSL https://raw.githubusercontent.com/firedevil183/invoiceplane-docker/main/docker-compose.yml -o docker-compose.yml
curl -fsSL https://raw.githubusercontent.com/firedevil183/invoiceplane-docker/main/.env.example -o .env
mkdir -p data/uploads data/logs data/storage && touch data/ipconfig.php && sudo chown -R 33:33 data
```

2. **Edit `.env`:** Set strong database passwords (`DB_PASSWORD`, `DB_ROOT_PASSWORD`) and your public `IP_URL`.

3. **Start the stack:**

```bash
docker compose up -d
```

Open `http://localhost:8080` (or your configured `IP_URL`) to complete the InvoicePlane setup wizard. Once finished, `DISABLE_SETUP=true` is applied automatically on the next restart.

---

## Persistent Volumes

| Container Path | Purpose |
| :--- | :--- |
| `/var/www/html/ipconfig.php` | Configuration & encryption key |
| `/var/www/html/uploads` | Customer files, attachments & generated PDFs |
| `/var/www/html/application/logs` | Application logs |
| `/var/www/html/storage` | Sessions & temporary files (required for `read_only: true`) |

---

## Essential Environment Variables

| Variable | Default | Description |
| :--- | :--- | :--- |
| `IP_URL` | `http://localhost:8080` | Public base URL (**required** for redirects) |
| `IP_DB_HOSTNAME` | `db` | MariaDB / MySQL host |
| `IP_DB_DATABASE` | `invoiceplane` | Database name |
| `IP_DB_USERNAME` | `invoiceplane` | Database user |
| `IP_DB_PASSWORD` | — | Database password |
| `PROXY_NETWORKS` | — | Trusted reverse proxy CIDRs (e.g. `"172.16.0.0/12 10.0.0.0/8"`) |
| `INSTALL_EINVOICE_TEMPLATES` | — | E-invoice templates to install on startup (e.g. `"zugferd-extended,facturx"`) |
| `REMOVE_INDEXPHP` | `true` | Clean URLs without `index.php` |
| `DISABLE_SETUP` | `false` | Disable setup wizard (`true` after setup) |

For the full list of variables (PHP limits, session tuning, Sumex, backups, and helper commands like `logs` and `download-einvoice-templates.sh`), visit the **[full documentation on GitHub](https://github.com/firedevil183de/invoiceplane-docker)**.

---

## Support

If this project saves you time in your homelab or business setup, consider supporting its ongoing maintenance and development:

- **Buy Me a Coffee:** [buymeacoffee.com/firedevil183](https://www.buymeacoffee.com/firedevil183)
