# azure-alerts-bicep-kit

Modular, opinionated, production-ready Azure Monitor alert rules in Bicep—aligned with Microsoft's [Azure Monitor Baseline Alerts (AMBA)](https://azure.github.io/azure-monitor-baseline-alerts/) and Azure Verified Modules (AVM) Bicep best practices.

Covers **11 opt-in alert packs** plus **two-tier Action Groups** with strict zero-warning linting, canonical formatting, and CI validation.

## Architecture

```mermaid
flowchart LR
  subgraph Signals["Azure Resources"]
    COMPUTE["Compute & Apps<br/>Container Apps, App Service + Plan, AKS"]
    DATA["Data & State<br/>Azure SQL, PostgreSQL Flexible,<br/>Cosmos DB, Storage, Key Vault"]
    OPS["Messaging, Logs & Health<br/>Service Bus DLQ, Log Analytics KQL,<br/>Service & Resource Health"]
  end

  subgraph Severity["Alert Severity Tier"]
    SEV1["Sev 1 — Critical<br/>(autoMitigate: true)"]
    SEV2["Sev 2 — Warning<br/>(autoMitigate: true)"]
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
  SEV1 --> AGC
  SEV2 --> AGW
```

## Repository Structure

```text
.
├── .github/workflows/validate.yml          # CI: format, lint, and build checks
├── bicepconfig.json                        # Strict Bicep analyzer rules + formatting config
├── main.bicep                              # Top-level orchestrator (resourceGroup scope)
├── types/
│   └── alert-types.bicep                   # Shared @export() config, tagsMap, and output types
├── modules/
│   ├── action-group.bicep                  # Action Group (Email, Webhook + Entra auth, SMS, RBAC)
│   ├── activity-log-health-alerts.bicep    # Service Health & Resource Health Activity Log alerts
│   ├── aks-alerts.bicep                    # AKS nodepool & pod-phase metric alerts
│   ├── app-service-alerts.bicep            # App Service site + optional Plan metric alerts
│   ├── container-apps-alerts.bicep         # Container Apps metric alerts
│   ├── cosmos-db-alerts.bicep              # Cosmos DB RU, 429 throttling & latency metric alerts
│   ├── key-vault-alerts.bicep              # Key Vault availability, saturation & latency alerts
│   ├── log-analytics-ingestion-alerts.bicep# Log Analytics KQL spike & 24h cap FinOps alerts
│   ├── postgresql-flexible-alerts.bicep    # PostgreSQL Flexible Server metric alerts
│   ├── service-bus-dlq-alerts.bicep        # Service Bus DLQ, server errors & throttling alerts
│   ├── sql-database-alerts.bicep           # Azure SQL Database metric alerts
│   └── storage-account-alerts.bicep        # Storage Account availability, latency & error alerts
├── examples/
│   ├── minimal.bicepparam                  # Single-tier Action Group using opinionated defaults
│   └── prod.bicepparam                     # Two-tier routing across all 11 alert packs
└── scripts/
    └── validate.sh                         # Format check (--fix supported), lint & compile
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

> **Tip:** Every alert pack activates automatically when its parameter array is non-empty (or when `serviceHealthEnabled` / `resourceHealthEnabled` is `true`). Omit any parameter to skip that module. Pass `existingCriticalActionGroupId` (and optionally `existingWarningActionGroupId`) to reuse existing Action Groups.

## Opinionated Alert Catalog

### Compute & Apps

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

### Data & State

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

#### Azure Cosmos DB (`modules/cosmos-db-alerts.bicep`)

| Alert Rule | Metric / Filter | Aggregation & Default Threshold | Eval / Window | Severity |
| :--- | :--- | :--- | :--- | :--- |
| `*-ru-high` | `NormalizedRUConsumption` (`CollectionName`) | `Maximum >= 85` (`normalizedRuThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 |
| `*-http-429` | `TotalRequests` (`StatusCode = '429'`) | `Total >= 10` (`throttled429Threshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 |
| `*-latency-high` | `ServerSideLatency` | `Average > 50` ms (`serverLatencyThresholdMs`; `0` disables) | `PT5M` / `PT15M` | Sev 2 |

### Messaging, Logs & Health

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

## Bicep Best Practices & Security

- **Strict analyzer enforcement (`bicepconfig.json`):** 25 core Bicep rules configured at `level: "error"`—including `no-explicit-any`, `no-unused-imports`, `no-loc-expr-outside-params`, `nested-deployment-template-scoping`, `secure-params-in-nested-deploy`, `max-params`, `max-outputs`, and `use-resource-symbol-reference`—plus canonical `formatting` settings.
- **Strongly typed schemas end-to-end:** Shared `@export()` types in [types/alert-types.bicep](types/alert-types.bicep) replace untyped `object`/`array` parameters and outputs with `tagsMap` (`{ *: string }`), bounded numeric constraints (`@minValue` / `@maxValue`), `@minLength(1)` guards, and typed output records.
- **Safe naming & ARM limits:** All nested module deployment names are bounded with `take(..., 64)`, and Action Group `groupShortName` strips `-`/`_` and truncates the prefix to 8 characters before appending `crit`/`warn` so short names stay `<= 12` chars and never collide.
- **Flexible environment parameter:** Uses `@minLength(2) @maxLength(12)` instead of a rigid `@allowed` list so teams can deploy `uat`, `canary`, `sandbox`, etc. without editing the template.
- **Webhook security:** Prefer `useAadAuth: true` (Microsoft Entra ID auth with `objectId`, `identifierUri`, and `tenantId`) over embedding secrets or tokens directly inside `serviceUri`. Note that Bicep prohibits `@secure()` on array properties inside user-defined types, so secret-bearing webhook URLs should never be committed in `.bicepparam` files.
- **Azure Monitor guardrails:**
  - `useCommonAlertSchema: true` across email, webhook, and ARM role receivers.
  - `autoMitigate: true` on all metric and scheduled query alerts (never paired with mutually exclusive `muteActionsDuration`).
  - `overrideQueryTimeRange: 'P2D'` stays within Azure Monitor's 48-hour KQL lookback cap.
  - `skipQueryValidation: true` default prevents failures on newly provisioned Log Analytics workspaces.
  - Regional placement: `global` for `actionGroups`, `metricAlerts`, and `activityLogAlerts`; workspace region for `scheduledQueryRules`.
- **Module metadata & CI:** Every template declares AVM-style `metadata name` and `metadata description`, and [.github/workflows/validate.yml](.github/workflows/validate.yml) runs `./scripts/validate.sh` on every push and pull request.

## Local Validation

Requires [Bicep CLI](https://learn.microsoft.com/azure/azure-resource-manager/bicep/install) (standalone `bicep` or via `az bicep`).

```bash
# Check formatting, strict linting, and compilation (zero warnings allowed)
./scripts/validate.sh

# Auto-format all .bicep files before validating
./scripts/validate.sh --fix
```
