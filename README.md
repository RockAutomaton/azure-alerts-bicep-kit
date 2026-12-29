# azure-alerts-bicep-kit

[![Validate Bicep](https://github.com/RockAutomaton/azure-alerts-bicep-kit/actions/workflows/validate.yml/badge.svg)](https://github.com/RockAutomaton/azure-alerts-bicep-kit/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Bicep](https://img.shields.io/badge/IaC-Bicep-0078D4?logo=microsoftazure&logoColor=white)](https://learn.microsoft.com/azure/azure-resource-manager/bicep/)
[![AMBA Aligned](https://img.shields.io/badge/Baseline-AMBA%20Aligned-2ea44f)](https://azure.github.io/azure-monitor-baseline-alerts/)

Modular, opinionated, production-ready Azure Monitor Observability-as-Code kit in Bicep—aligned with Microsoft's [Azure Monitor Baseline Alerts (AMBA)](https://azure.github.io/azure-monitor-baseline-alerts/) and Azure Verified Modules (AVM) best practices.

Includes **14 opt-in alert packs**, **two-tier Action Groups**, **maintenance-window Alert Processing Rules**, a shared **Azure Monitor Workbook**, **linked SRE triage runbooks**, zero-dependency **contract tests**, and **PSRule for Azure** CI.

## Architecture

```mermaid
flowchart LR
  subgraph Signals["Azure Resources (14 Packs)"]
    COMPUTE["Compute & Ingress<br/>Container Apps, App Service + Plan,<br/>AKS, App Gateway, VMs"]
    DATA["Data, Cache & Security<br/>Azure SQL, PostgreSQL Flexible,<br/>Cosmos DB, Redis, Storage, Key Vault"]
    OPS["Messaging, Logs & Health<br/>Service Bus DLQ, Log Analytics KQL,<br/>Service & Resource Health"]
  end

  subgraph Severity["Alert Severity Tier"]
    SEV1["Sev 1 — Critical<br/>(autoMitigate: true)"]
    SEV2["Sev 2 — Warning<br/>(autoMitigate: true)"]
  end

  subgraph Control["Suppression & Visibility"]
    APR["Alert Processing Rules<br/>(Weekly Maintenance Windows)"]
    WB["Azure Monitor Workbook<br/>(Active Alerts + Ingestion)"]
  end

  subgraph Routing["Action Groups (Common Alert Schema)"]
    AGC["Critical Action Group<br/>Email / SMS / Webhook / RBAC"]
    AGW["Warning Action Group<br/>(optional; falls back to Critical)"]
  end

  COMPUTE --> SEV1
  COMPUTE --> SEV2
  DATA --> SEV1
  DATA --> SEV2
  OPS --> SEV1
  OPS --> SEV2
  SEV1 --> APR --> AGC
  SEV2 --> APR --> AGW
  SEV1 -.-> WB
  SEV2 -.-> WB
```

## Repository Structure

```text
.
├── .github/
│   ├── dependabot.yml                      # Weekly GitHub Actions dependency updates
│   └── workflows/validate.yml              # CI: format, lint, build, contract tests & PSRule
├── bicepconfig.json                        # Strict 25-rule Bicep analyzer + formatting config
├── ps-rule.yaml                            # PSRule for Azure configuration
├── main.bicep                              # Top-level orchestrator (resourceGroup scope)
├── types/
│   └── alert-types.bicep                   # Shared @export() config, tagsMap, and output types
├── dashboards/
│   └── alerts-overview.workbook.json       # Shared Azure Monitor Workbook definition
├── docs/
│   └── runbooks/                           # Actionable SRE triage runbooks linked from alerts
│       ├── container-apps-crash-loop.md
│       ├── cosmos-db-throttling.md
│       ├── log-analytics-ingestion-spike.md
│       └── service-bus-dlq.md
├── modules/
│   ├── action-group.bicep                  # Action Group (Email, Webhook + Entra auth, SMS, RBAC)
│   ├── activity-log-health-alerts.bicep    # Service Health & Resource Health Activity Log alerts
│   ├── aks-alerts.bicep                    # AKS nodepool & pod-phase metric alerts
│   ├── alert-processing-rule.bicep         # Weekly maintenance suppression rules
│   ├── alerts-workbook.bicep               # Shared Azure Monitor Workbook deployment
│   ├── app-gateway-alerts.bicep            # Application Gateway backend/5xx/failure alerts
│   ├── app-service-alerts.bicep            # App Service site + optional Plan metric alerts
│   ├── container-apps-alerts.bicep         # Container Apps metric alerts
│   ├── cosmos-db-alerts.bicep              # Cosmos DB RU, 429 throttling & latency alerts
│   ├── key-vault-alerts.bicep              # Key Vault availability, saturation & latency alerts
│   ├── log-analytics-ingestion-alerts.bicep# Log Analytics KQL spike & 24h cap FinOps alerts
│   ├── postgresql-flexible-alerts.bicep    # PostgreSQL Flexible Server metric alerts
│   ├── redis-cache-alerts.bicep            # Azure Cache for Redis memory, load & client alerts
│   ├── service-bus-dlq-alerts.bicep        # Service Bus DLQ, server errors & throttling alerts
│   ├── sql-database-alerts.bicep           # Azure SQL Database metric alerts
│   ├── storage-account-alerts.bicep        # Storage Account availability, latency & error alerts
│   └── virtual-machine-alerts.bicep        # VM CPU, available memory & OS disk queue alerts
├── examples/
│   ├── minimal.bicepparam                  # Single-tier Action Group using opinionated defaults
│   └── prod.bicepparam                     # Two-tier routing across all 14 packs, APR & workbook
├── tests/
│   └── test_bicep_contracts.py             # Zero-dependency compiled ARM contract test suite
├── scripts/
│   └── validate.sh                         # Format check (--fix), lint, build & contract tests
├── CHANGELOG.md
└── LICENSE
```

## Quickstart: One-Command Deployment

### Option 1: Zero-file inline deployment

Deploy Action Groups and any combination of alert packs directly with `az deployment group create`:

```bash
az deployment group create \
  --resource-group rg-my-workload-prod \
  --template-file main.bicep \
  --parameters \
    workloadName='orders' \
    environment='prod' \
    criticalEmailAddresses='["oncall@example.com"]' \
    containerApps='[{"resourceId":"/subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.App/containerApps/<app-name>"}]' \
    serviceBusNamespaces='[{"namespaceId":"/subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.ServiceBus/namespaces/<sb-name>"}]' \
    logAnalyticsWorkspaces='[{"workspaceId":"/subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.OperationalInsights/workspaces/<law-name>"}]'
```

### Option 2: Parameter file (`.bicepparam`)

Copy [examples/prod.bicepparam](examples/prod.bicepparam) to a local file (for example, `prod.local.bicepparam` — gitignored by default), replace the placeholder resource IDs and endpoints, preview with `what-if`, and deploy:

```bash
# Optional dry-run preview
az deployment group what-if \
  --resource-group rg-orders-prod \
  --template-file main.bicep \
  --parameters prod.local.bicepparam

# Deploy
az deployment group create \
  --resource-group rg-orders-prod \
  --template-file main.bicep \
  --parameters prod.local.bicepparam
```

> **Tip:** Every alert pack activates automatically when its parameter array is non-empty (or when `serviceHealthEnabled`, `resourceHealthEnabled`, or `workbook.enabled` is `true`). Omit any parameter to skip that module. Pass `existingCriticalActionGroupId` (and optionally `existingWarningActionGroupId`) to reuse existing Action Groups.

## Opinionated Alert Catalog

### Compute & Ingress

#### Container Apps (`modules/container-apps-alerts.bicep`)

| Alert Rule | Metric / Filter | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-cpu-high` | `CpuPercentage` | `Average > 85` (`cpuThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-mem-high` | `MemoryPercentage` | `Average > 85` (`memoryThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-restarts` | `RestartCount` | `Total >= 3` (`restartCountThreshold`) | `PT5M` / `PT15M` | Sev 1 |
| `*-http-5xx` | `Requests` (`statusCodeCategory = '5xx'`) | `Total >= 10` (`http5xxThreshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 |
| `*-replicas-low` | `Replicas` | `Average < minReplicasThreshold` (`0` = disabled) | `PT1M` / `PT5M` | Sev 1 |

#### App Service & Plan (`modules/app-service-alerts.bicep`)

Uses `HttpResponseTime` (avoiding the deprecated `AverageResponseTime` metric) on `Microsoft.Web/sites`, and deploys plan CPU/memory rules on `Microsoft.Web/serverfarms` only when `appServicePlanId` is provided.

| Alert Rule | Metric / Namespace | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-http-5xx` | `Http5xx` (`Microsoft.Web/sites`) | `Total >= 10` (`http5xxThreshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 |
| `*-resp-time` | `HttpResponseTime` (`Microsoft.Web/sites`) | `Average > 5` s (`responseTimeThresholdSec`; `0` disables) | `PT1M` / `PT5M` | Sev 2 |
| `*-cpu-high` | `CpuPercentage` (`Microsoft.Web/serverfarms`) | `Average > 85` (`planCpuThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-mem-high` | `MemoryPercentage` (`Microsoft.Web/serverfarms`) | `Average > 85` (`planMemoryThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |

#### AKS Managed Clusters (`modules/aks-alerts.bicep`)

Node rules split by `nodepool`. Pod health filters by `phase` only (avoiding the retiring `pod` dimension).

| Alert Rule | Metric / Filter | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-node-cpu` | `node_cpu_usage_percentage` (`nodepool`) | `Average > 85` (`nodeCpuThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-node-mem` | `node_memory_working_set_percentage` (`nodepool`) | `Average > 85` (`nodeMemoryThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-node-disk` | `node_disk_usage_percentage` (`nodepool`) | `Average > 85` (`nodeDiskThresholdPercent`) | `PT5M` / `PT15M` | Sev 1 |
| `*-pods-unhealthy` | `kube_pod_status_phase` (`phase` in `Failed`, `Pending`) | `Average >= 1` (`unhealthyPodsThreshold`; `0` disables) | `PT5M` / `PT15M` | Sev 1 |

#### Application Gateway (`modules/app-gateway-alerts.bicep`)

| Alert Rule | Metric / Filter | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-unhealthy-hosts` | `UnhealthyHostCount` (`BackendSettingsPool`) | `Average >= 1` (`unhealthyHostThreshold`) | `PT1M` / `PT5M` | Sev 1 |
| `*-http-5xx` | `ResponseStatus` (`HttpStatusGroup = '5xx'`) | `Total >= 10` (`http5xxThreshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 |
| `*-failed-reqs` | `FailedRequests` (`BackendSettingsPool`) | `Total >= 10` (`failedRequestsThreshold`; `0` disables) | `PT5M` / `PT15M` | Sev 2 |

#### Virtual Machines (`modules/virtual-machine-alerts.bicep`)

| Alert Rule | Metric | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-cpu-high` | `Percentage CPU` | `Average > 85` (`cpuThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-mem-low` | `Available Memory Bytes` | `Average < 512 MiB` (`minAvailableMemoryMb`; `0` disables) | `PT1M` / `PT5M` | Sev 1 |
| `*-disk-queue` | `OS Disk Queue Depth` | `Average > 32` (`osDiskQueueDepthThreshold`; `0` disables) | `PT5M` / `PT15M` | Sev 2 |

### Data, Cache & Security

#### Azure SQL Database (`modules/sql-database-alerts.bicep`)

| Alert Rule | Metric | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-cpu-high` | `cpu_percent` | `Average > 85` (`cpuThresholdPercent`; `0` disables) | `PT1M` / `PT5M` | Sev 2 |
| `*-dtu-high` | `dtu_consumption_percent` | `Average > dtuThresholdPercent` (`0` = disabled) | `PT1M` / `PT5M` | Sev 2 |
| `*-storage-high` | `storage_percent` | `Maximum >= 85` (`storageThresholdPercent`; `0` disables) | `PT5M` / `PT15M` | Sev 1 |
| `*-deadlocks` | `deadlock` | `Total >= 1` (`deadlockThreshold`; `0` disables) | `PT5M` / `PT5M` | Sev 2 |
| `*-conn-failed` | `connection_failed` | `Total >= 5` (`failedConnectionsThreshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 |

#### PostgreSQL Flexible Server (`modules/postgresql-flexible-alerts.bicep`)

| Alert Rule | Metric | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-cpu-high` | `cpu_percent` | `Average > 85` (`cpuThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-mem-high` | `memory_percent` | `Average > 85` (`memoryThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-storage-high` | `storage_percent` | `Maximum >= 85` (`storageThresholdPercent`) | `PT5M` / `PT15M` | Sev 1 |
| `*-iops-high` | `disk_iops_consumed_percentage` | `Average > 85` (`iopsThresholdPercent`; `0` disables) | `PT5M` / `PT15M` | Sev 2 |
| `*-conns-high` | `active_connections` | `Maximum >= activeConnectionsThreshold` (`0` = disabled) | `PT1M` / `PT5M` | Sev 2 |

#### Azure Cosmos DB (`modules/cosmos-db-alerts.bicep`)

| Alert Rule | Metric / Filter | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-ru-high` | `NormalizedRUConsumption` (`CollectionName`) | `Maximum >= 85` (`normalizedRuThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-http-429` | `TotalRequests` (`StatusCode = '429'`) | `Total >= 10` (`throttled429Threshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 |
| `*-latency-high` | `ServerSideLatency` | `Average > 50` ms (`serverLatencyThresholdMs`; `0` disables) | `PT5M` / `PT15M` | Sev 2 |

#### Azure Cache for Redis (`modules/redis-cache-alerts.bicep`)

| Alert Rule | Metric | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-mem-high` | `usedmemorypercentage` | `Average > 85` (`usedMemoryThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-server-load` | `serverLoad` | `Average > 80` (`serverLoadThresholdPercent`) | `PT1M` / `PT5M` | Sev 1 |
| `*-conns-high` | `connectedclients` | `Maximum >= connectedClientsThreshold` (`0` = disabled) | `PT5M` / `PT5M` | Sev 2 |

#### Storage Account (`modules/storage-account-alerts.bicep`)

| Alert Rule | Metric / Filter | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-avail-low` | `Availability` | `Average < 99` (`minAvailabilityPercent`) | `PT1M` / `PT5M` | Sev 1 |
| `*-latency-high` | `SuccessE2ELatency` | `Average > 1000` ms (`e2eLatencyThresholdMs`; `0` disables) | `PT5M` / `PT15M` | Sev 2 |
| `*-tx-errors` | `Transactions` (`ResponseType` in throttling/server errors) | `Total >= 10` (`errorTransactionsThreshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 |

#### Key Vault (`modules/key-vault-alerts.bicep`)

| Alert Rule | Metric | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-avail-low` | `Availability` | `Average < 99` (`minAvailabilityPercent`) | `PT1M` / `PT5M` | Sev 1 |
| `*-saturation` | `SaturationShoebox` | `Average > 75` (`saturationThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-latency-high` | `ServiceApiLatency` | `Average > 1000` ms (`latencyThresholdMs`; `0` disables) | `PT5M` / `PT15M` | Sev 2 |

### Messaging, Logs, Health & Suppression

#### Service Bus (`modules/service-bus-dlq-alerts.bicep`)

All rules split by `EntityName` (default `['*']`).

| Alert Rule | Metric / Filter | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-dlq-warn` | `DeadletteredMessages` (`EntityName`) | `Maximum >= 1` (`dlqWarningThreshold`) | `PT5M` / `PT5M` | Sev 2 |
| `*-dlq-crit` | `DeadletteredMessages` (`EntityName`) | `Maximum >= 50` (`dlqCriticalThreshold`) | `PT1M` / `PT5M` | Sev 1 |
| `*-server-errors` | `ServerErrors` (`EntityName`) | `Total >= 5` (`serverErrorsThreshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 |
| `*-throttled` | `ThrottledRequests` (`EntityName`) | `Total >= 20` (`throttledRequestsThreshold`; `0` disables) | `PT5M` / `PT15M` | Sev 2 |

#### Log Analytics Ingestion (`modules/log-analytics-ingestion-alerts.bicep`)

| Alert Rule | Signal / KQL | Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-ingestion-spike` | `Usage` (`IsBillable == true`) last 1h vs preceding 47h avg per `DataType` | `Count > 0` where `CurrentHourMB >= 1024` and (`BaselineAvgMB == 0` or `SpikeRatio >= 3`) | `PT1H` / `PT1H` (`overrideQueryTimeRange: P2D`) | Sev 2 |
| `*-daily-cap` | `Usage` (`IsBillable == true`) summed into `TotalBillableGB` | `Maximum >= 25` GB (`dailyCapGb`; `0` disables) | `PT1H` / `P1D` | Sev 1 |

#### Service & Resource Health (`modules/activity-log-health-alerts.bicep`)

| Alert Rule | Category / Condition | Scope | Action Group |
| :--- | :--- | :--- | :--- |
| `*-health-service` | `ServiceHealth` (`Incident`, `Maintenance`, `ActionRequired`) | `subscription().id` | Critical |
| `*-health-resource` | `ResourceHealth` (`Unavailable`, `Degraded`) | `resourceHealthScopeId` (default: `resourceGroup().id`) | Critical |

#### Maintenance Windows & Workbook

- **Alert Processing Rules (`modules/alert-processing-rule.bicep`):** Weekly recurring `RemoveAllActionGroups` rules suppress notifications during planned patching while continuing to record alert events in Azure Monitor.
- **Azure Monitor Workbook (`modules/alerts-workbook.bicep`):** Shared single-pane dashboard (`dashboards/alerts-overview.workbook.json`) displaying active alerts by severity via Resource Graph and the top 20 billable Log Analytics tables over the last 24 hours.

## Runbooks

Actionable triage guides linked directly from high-severity alert descriptions and `customProperties`:

| Alert Family | Runbook |
| :--- | :--- |
| Service Bus DLQ depth | [docs/runbooks/service-bus-dlq.md](docs/runbooks/service-bus-dlq.md) |
| Log Analytics ingestion spike & daily cap | [docs/runbooks/log-analytics-ingestion-spike.md](docs/runbooks/log-analytics-ingestion-spike.md) |
| Container Apps crash loop / restarts | [docs/runbooks/container-apps-crash-loop.md](docs/runbooks/container-apps-crash-loop.md) |
| Cosmos DB HTTP 429 throttling | [docs/runbooks/cosmos-db-throttling.md](docs/runbooks/cosmos-db-throttling.md) |

## Estimated Azure Monitor Cost (FinOps)

Indicative pay-as-you-go list prices (verify current regional pricing on the [Azure Monitor pricing page](https://azure.microsoft.com/pricing/details/monitor/)):

| Resource Type | Unit Cost (Approx.) | Typical `examples/prod.bicepparam` Qty | Est. Monthly Cost |
| :--- | :--- | :--- | :--- |
| Metric Alerts (`metricAlerts`) | ~\$0.10 / metric time-series monitored | ~45 rules | ~\$4.50+ (scales with dimension series) |
| Scheduled Query Rules (`scheduledQueryRules`) | ~\$1.50 / rule (`PT1H` eval) | 2 rules | ~\$3.00 |
| Activity Log Alerts (`activityLogAlerts`) | \$0.00 | 2 rules | \$0.00 |
| Alert Processing Rules (`actionRules`) | \$0.00 | 1 rule | \$0.00 |
| Action Groups & Workbooks | \$0.00 (SMS/voice billed per message) | 2 groups + 1 workbook | \$0.00 |
| **Total baseline overhead** | — | — | **~\$7.50 / month** |

> A single caught runaway Log Analytics ingestion loop (for example, 50 GB/day extra at ~\$2.76/GB ≈ \$138/day) pays for this entire alerting stack in minutes.

## Bicep Best Practices & Security

- **Strict analyzer enforcement (`bicepconfig.json`):** 25 core Bicep rules at `level: "error"` plus canonical `formatting` settings.
- **Strongly typed schemas end-to-end:** Shared `@export()` types in [types/alert-types.bicep](types/alert-types.bicep) enforce `tagsMap` (`{ *: string }`), numeric bounds (`@minValue` / `@maxValue`), `@minLength(1)` guards, and strongly typed outputs.
- **Safe naming & ARM limits:** All nested deployment names are bounded with `take(..., 64)`, and Action Group `groupShortName` strips `-`/`_` and truncates the prefix to 8 chars before appending `crit`/`warn` (`<= 12` chars, collision-free).
- **Webhook security:** Prefer `useAadAuth: true` (Microsoft Entra ID auth) over embedding secrets inside `serviceUri`. Never commit secret-bearing webhook URLs in `.bicepparam` files.
- **Azure Monitor guardrails:** Common Alert Schema enabled by default, `autoMitigate: true` without mutually exclusive `muteActionsDuration`, `overrideQueryTimeRange: 'P2D'` 48-hour KQL lookback cap, `skipQueryValidation: true` for fresh workspaces, and `global` vs. regional placement.

## Publishing to a Private Bicep Registry (ACR)

Platform teams can publish individual modules into an Azure Container Registry for versioned cross-repo reuse:

```bash
bicep publish modules/service-bus-dlq-alerts.bicep \
  --target br:<myregistry>.azurecr.io/bicep/modules/service-bus-dlq-alerts:1.1.0 \
  --documentation-uri https://github.com/RockAutomaton/azure-alerts-bicep-kit
```

Consume from another Bicep template:

```bicep
module sbAlerts 'br:<myregistry>.azurecr.io/bicep/modules/service-bus-dlq-alerts:1.1.0' = {
  name: 'orders-sb-alerts'
  params: {
    namePrefix: 'orders-prod'
    config: {
      namespaceId: serviceBus.id
    }
    criticalActionGroupId: criticalAg.id
    warningActionGroupId: warningAg.id
  }
}
```

## Local Validation & Testing

Requires [Bicep CLI](https://learn.microsoft.com/azure/azure-resource-manager/bicep/install) (standalone `bicep` or via `az bicep`) and Python 3 (for zero-dependency contract tests).

```bash
# Check formatting, strict linting, compilation, and run contract tests
./scripts/validate.sh

# Auto-format all .bicep files before validating
./scripts/validate.sh --fix

# Run contract tests standalone
python3 -m unittest discover -s tests -v
```

GitHub Actions ([.github/workflows/validate.yml](.github/workflows/validate.yml)) runs the full validation suite **plus [PSRule for Azure](https://azure.github.io/PSRule.Rules.Azure/)** (`ps-rule.yaml`) on every push and pull request to `main`.

## Need This Deployed in Your Azure Tenant?

I deliver fixed-fee Azure alerting, IaC, and health-check sprints directly into your subscription via **Rock Automaton** — [see services & pricing →](https://yellow-water-08d0f590f.5.azurestaticapps.net/#services)

## License

Released under the [MIT License](LICENSE).
