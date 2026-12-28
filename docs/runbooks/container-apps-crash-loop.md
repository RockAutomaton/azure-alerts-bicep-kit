# Runbook: Container Apps Crash Loop / Restart Spike

- **Alerts:** `*-ca-*-restarts` (Sev 1, `>= 3` restarts in 15m)
- **Metric:** `RestartCount`

## 1. Check Active Revisions & Replica Health

```bash
az containerapp revision list \
  --resource-group <rg> \
  --name <app-name> \
  --query "[].{revision:name, active:properties.active, traffic:properties.trafficWeight, health:properties.healthState, running:properties.runningState}" \
  -o table
```

## 2. Inspect System & Console Logs

```kusto
// System lifecycle events (OOMKilled, probe failures, image pull errors)
ContainerAppSystemLogs_CL
| where TimeGenerated > ago(30m) and ContainerAppName_s == "<app-name>"
| project TimeGenerated, RevisionName_s, ReplicaName_s, Reason_s, Log_s
| order by TimeGenerated desc
| take 50
```

```kusto
// Recent application stdout/stderr leading up to exit
ContainerAppConsoleLogs_CL
| where TimeGenerated > ago(30m) and ContainerAppName_s == "<app-name>"
| project TimeGenerated, RevisionName_s, Stream_s, Log_s
| order by TimeGenerated desc
| take 100
```

## 3. Common Root Causes & Actions

- **Exit code `137` / `OOMKilled`:** Check `MemoryPercentage` trend. Roll back or increase memory limit, and profile recent allocations.
- **Liveness/startup probe failures:** Confirm the app listens on the configured target port and responds quickly before the probe timeout.
- **Missing secrets / failed config:** Verify Key Vault references and Managed Identity RBAC assignments.
- **Bad image or config rollout:** Shift 100% of ingress traffic back to the last known-good revision:

```bash
az containerapp ingress traffic set \
  --resource-group <rg> \
  --name <app-name> \
  --revision-weight <previous-good-revision>=100
```

## 4. Verify Recovery

Confirm `RestartCount` flattens to `0`, `http-5xx` stays quiet, and the Sev 1 alert auto-resolves (`autoMitigate: true`).
