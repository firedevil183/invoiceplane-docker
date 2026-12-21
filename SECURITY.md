# Security Policy

## Supported Versions

Security updates and container rebuilds are provided for the latest stable InvoicePlane release tags (`latest` / current `1.7.x`) as well as the `dev` tag. Older tags are not maintained.

| Version / Tag | Supported          |
| ------------- | ------------------ |
| `latest` (`1.7.x`) | :white_check_mark: |
| `dev`         | :white_check_mark: |
| `< 1.7.0`     | :x:                |

## Reporting a Vulnerability

### Container Image, Dockerfile, or Configuration Issues
If you discover a security vulnerability in this Docker image, the `Dockerfile`, `docker-entrypoint.sh`, or the default `docker-compose.yml` configuration:

1. **Please do not open a public GitHub issue.**
2. Report the vulnerability privately using **GitHub Private Vulnerability Reporting** via the **Security** tab of this repository (*Security → Advisories → Report a vulnerability*).
3. Include a clear description of the issue, steps to reproduce, and potential impact.

You can expect an initial response within **72 hours**. Once verified, a fix will be prepared and new container images will be published.

### Upstream InvoicePlane Vulnerabilities
If the vulnerability affects the upstream **InvoicePlane** PHP application itself rather than the Docker packaging:
* Please report it directly to the upstream project via the [InvoicePlane Security Advisories](https://github.com/InvoicePlane/InvoicePlane/security/advisories) page.
