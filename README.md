# azure-alerts-bicep-kit

Modular, opinionated, production-ready Azure Monitor alert rules in Bicep—covering **Container Apps**, **Service Bus dead-letter queues (DLQ)**, **Log Analytics ingestion spikes (KQL)**, and **two-tier Action Groups** with zero warnings under strict linting.

## Architecture

```mermaid
flowchart LR
  subgraph Signals["Azure Resources"]
    CA["Container Apps<br/>(CPU, Memory, Restarts,<br/>HTTP 5xx, Replicas)"]
    SB["Service Bus Namespace<br/>(DLQ Depth, Server Errors,<br/>Throttled Requests)"]
    LAW["Log Analytics Workspace<br/>(Usage KQL: 48h Spike,<br/>24h Billable Cap)"]
  end

  subgraph Severity["Alert Severity Tier"]
    SEV1["Sev 1 — Critical<br/>(autoMitigate: true)"]
    SEV2["Sev 2 — Warning<br/>(autoMitigate: true)"]
  end

  subgraph Routing["Action Groups (Common Alert Schema)"]
    AGC["Critical Action Group<br/>Email / SMS / Webhook / RBAC"]
    AGW["Warning Action Group<br/>(optional; falls back to Critical)"]
  end

  CA --> SEV1
  CA --> SEV2
  SB --> SEV1
  SB --> SEV2
  LAW --> SEV1
  LAW --> SEV2
  SEV1 --> AGC
  SEV2 --> AGW
```

## Repository Structure

```text
.
├── bicepconfig.json                        # Strict Bicep analyzer rules (warnings promoted to errors)
├── main.bicep                              # Top-level orchestrator (resourceGroup scope)
├── types/
│   └── alert-types.bicep                   # Shared @export() user-defined Bicep types
├── modules/
│   ├── action-group.bicep                  # Action Group (Email, Webhook + Entra auth, SMS, ARM Role)
│   ├── container-apps-alerts.bicep         # 5 Container Apps metric alert rules
│   ├── service-bus-dlq-alerts.bicep        # 4 Service Bus metric alert rules (split by EntityName)
│   └── log-analytics-ingestion-alerts.bicep# 2 Log Analytics scheduled query (KQL) FinOps rules
├── examples/
│   ├── minimal.bicepparam                  # Single-tier Action Group using opinionated defaults
│   └── prod.bicepparam                     # Two-tier routing + custom per-workload thresholds
└── scripts/
    └── validate.sh                         # Lints and compiles all .bicep and .bicepparam files
```

## Quickstart: One-Command Deployment

### Option 1: Zero-file inline deployment

Deploy Action Groups and all three alert packs directly with `az deployment group create`:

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

> **Tip:** Each alert pack activates automatically when its array (`containerApps`, `serviceBusNamespaces`, `logAnalyticsWorkspaces`) is non-empty. Omit any array (or pass `[]`) to skip that module. To reuse existing Action Groups, pass `existingCriticalActionGroupId` (and optionally `existingWarningActionGroupId`).

## Opinionated Alert Catalog

### Container Apps (`modules/container-apps-alerts.bicep`)

| Alert Rule | Metric / Filter | Aggregation & Threshold | Eval / Window | Severity | Rationale |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `*-cpu-high` | `CpuPercentage` | `Average > 85` (override via `cpuThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 | Sustained CPU saturation warning before throttling or latency spikes. |
| `*-mem-high` | `MemoryPercentage` | `Average > 85` (override via `memoryThresholdPercent`) | `PT1M` / `PT5M` | Sev 2 | Early warning ahead of OOM kills. |
| `*-restarts` | `RestartCount` | `Total >= 3` (override via `restartCountThreshold`) | `PT5M` / `PT15M` | Sev 1 | Detects crash loops, bad rollouts, and repeated OOM restarts. |
| `*-http-5xx` | `Requests` (`statusCodeCategory = '5xx'`) | `Total >= 10` (override via `http5xxThreshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 | Immediate signal for server-side HTTP failures. Set `0` for non-HTTP workers. |
| `*-replicas-low` | `Replicas` | `Average < minReplicasThreshold` (default `0` = disabled) | `PT1M` / `PT5M` | Sev 1 | Optional availability floor for non-scale-to-zero services (`>= 1` to enable). |

### Service Bus (`modules/service-bus-dlq-alerts.bicep`)

All rules include the `EntityName` dimension (default `['*']`) so Azure Monitor splits alert instances per queue or topic.

| Alert Rule | Metric / Filter | Aggregation & Threshold | Eval / Window | Severity | Rationale |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `*-dlq-warn` | `DeadletteredMessages` (`EntityName`) | `Maximum >= 1` (override via `dlqWarningThreshold`) | `PT5M` / `PT5M` | Sev 2 | Catches the first poison message before backlogs accumulate. |
| `*-dlq-crit` | `DeadletteredMessages` (`EntityName`) | `Maximum >= 50` (override via `dlqCriticalThreshold`) | `PT1M` / `PT5M` | Sev 1 | Pages on-call when dead-lettering indicates a systemic consumer outage. |
| `*-server-errors` | `ServerErrors` (`EntityName`) | `Total >= 5` (override via `serverErrorsThreshold`; `0` disables) | `PT1M` / `PT5M` | Sev 1 | Detects Service Bus service-side failures. |
| `*-throttled` | `ThrottledRequests` (`EntityName`) | `Total >= 20` (override via `throttledRequestsThreshold`; `0` disables) | `PT5M` / `PT15M` | Sev 2 | Surfaces SKU throughput limits or hot-partition bursts. |

### Log Analytics Ingestion (`modules/log-analytics-ingestion-alerts.bicep`)

| Alert Rule | Signal / KQL | Threshold | Eval / Window | Severity | Rationale |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `*-ingestion-spike` | `Usage` (`IsBillable == true`) comparing last 1h vs preceding 47h avg per `DataType` | `Count > 0` where `CurrentHourMB >= 1024` and (`BaselineAvgMB == 0` or `SpikeRatio >= 3`) | `PT1H` / `PT1H` (`overrideQueryTimeRange: P2D`) | Sev 2 | Spots runaway verbose logging or chatty tables quickly while avoiding low-volume noise. |
| `*-daily-cap` | `Usage` (`IsBillable == true`) summed into `TotalBillableGB` | `Maximum >= 25` GB (override via `dailyCapGb`; `0` disables) | `PT1H` / `P1D` | Sev 1 | Hard FinOps guardrail before runaway ingestion causes a surprise bill. |

## Design Decisions & Azure Monitor Guardrails

- **Common Alert Schema by default:** Email, webhook, and ARM role receivers default to `useCommonAlertSchema: true` for consistent JSON payloads across integrations.
- **Two-tier Action Group routing:** Supply `warningEmailAddresses` and/or `warningWebhookReceivers` (or `existingWarningActionGroupId`) to route Sev 2 alerts separately from Sev 1 pages. When omitted, Sev 2 alerts fall back to the critical Action Group so no signal is silently dropped.
- **48-hour KQL lookback cap (`overrideQueryTimeRange: 'P2D'`):** Azure Monitor enforces a maximum 48-hour query range on `scheduledQueryRules`. The ingestion spike query compares the latest 1 hour against the preceding 47 hours (`ago(48h) .. ago(1h)`) to stay strictly within platform limits.
- **Stateful alerts (`autoMitigate: true`):** Every metric and log alert auto-resolves once the condition clears. `muteActionsDuration` is intentionally omitted on `scheduledQueryRules` because Azure rejects it when `autoMitigate` is `true`.
- **Per-entity & per-table dimension splitting:** Service Bus alerts split by `EntityName` and the ingestion spike rule splits by `DataType`, pinpointing the exact queue, topic, or log table causing the alert.
- **Fresh workspace safety (`skipQueryValidation: true`):** Scheduled query rules default to `skipQueryValidation: true` so deployments succeed on newly provisioned workspaces before `Usage` rows exist.
- **Regional placement:** `actionGroups` and `metricAlerts` deploy with `location: 'global'`, while `scheduledQueryRules` deploy to `config.workspaceLocation ?? location` (matching the target Log Analytics workspace region).
- **Composable modules:** Each file under `modules/` can also be consumed independently in an existing Bicep repository alongside [types/alert-types.bicep](types/alert-types.bicep).

## Local Validation

Requires [Bicep CLI](https://learn.microsoft.com/azure/azure-resource-manager/bicep/install) (standalone `bicep` or via `az bicep`).

```bash
./scripts/validate.sh
```

This runs strict linting (`bicepconfig.json` promotes key rules to errors) and full compilation across `main.bicep`, `types/*.bicep`, `modules/*.bicep`, and `examples/*.bicepparam`, failing on any warning or error.
