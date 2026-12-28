# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **Networking, caching, and IaaS alert packs:**
  - `modules/app-gateway-alerts.bicep` (unhealthy hosts, HTTP 5xx, failed requests).
  - `modules/redis-cache-alerts.bicep` (used memory, server load, optional connected clients).
  - `modules/virtual-machine-alerts.bicep` (CPU percentage, available memory bytes, OS disk queue depth).
- **Maintenance window suppression:** `modules/alert-processing-rule.bicep` (`Microsoft.AlertsManagement/actionRules@2021-08-08`) with weekly recurring `RemoveAllActionGroups` schedules.
- **Observability-as-Code workbook:** `modules/alerts-workbook.bicep` and `dashboards/alerts-overview.workbook.json` (active alerts by severity via Resource Graph + top 20 billable Log Analytics tables).
- **Incident triage runbooks:** `docs/runbooks/` covering Service Bus DLQ, Log Analytics ingestion spikes, Container Apps crash loops, and Cosmos DB HTTP 429 throttling—linked from alert descriptions and `customProperties`.
- **Automated contract tests:** `tests/test_bicep_contracts.py` (zero-dependency `unittest` suite) integrated into `scripts/validate.sh` and GitHub Actions.
- **PSRule for Azure CI:** `ps-rule.yaml` and `ps-rule` job in `.github/workflows/validate.yml`.
- **Open-source hygiene:** MIT `LICENSE`, `CHANGELOG.md`, `.github/dependabot.yml`, README badges, FinOps cost table, and private ACR Bicep Registry publishing guide.

## [1.1.0] - 2026-12-28

### Added
- 8 AMBA-aligned alert packs: App Service + Plan, Azure SQL Database, PostgreSQL Flexible Server, Storage Account, Key Vault, Cosmos DB, AKS, and Service/Resource Health Activity Log alerts.
- Expanded `bicepconfig.json` to 25 core analyzer rules at `error` level plus canonical formatting settings.
- Shared `tagsMap`, `@minLength`/`@minValue`/`@maxValue` constraints, and strongly typed output records in `types/alert-types.bicep`.
- AVM-style `metadata` headers across all `.bicep` files and GitHub Actions validation workflow.

### Fixed
- Bounded Action Group `groupShortName` prefix to 8 characters so `crit`/`warn` suffixes stay `<= 12` chars without colliding.
- Bounded nested module deployment names with `take(..., 64)`.
- Relaxed `environment` parameter from `@allowed` to `@minLength(2) @maxLength(12)`.

## [1.0.0] - 2026-12-28

### Added
- Initial modular Bicep kit with Action Groups, Container Apps alerts, Service Bus DLQ alerts, Log Analytics ingestion spike & daily cap KQL alerts, `examples/`, `scripts/validate.sh`, and one-command `az deployment group create` documentation.
