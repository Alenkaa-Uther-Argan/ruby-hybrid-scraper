# Security Policy

## Supported Versions
Only the latest release is supported.

## Reporting a Vulnerability
Please report security issues privately via GitHub Security Advisories or by contacting the maintainer. Do not open public issues for vulnerabilities.

## Safe Usage
- Do not enable `allow_private_urls` in production or untrusted environments.
- Treat scraped content as untrusted.
- Avoid logging secrets; the library redacts common patterns but cannot guarantee all.