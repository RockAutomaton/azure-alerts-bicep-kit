# Runbook: Log Analytics Ingestion Spike & Daily Cap

- **Alerts:** `*-law-*-ingestion-spike` (Sev 2, `>= 3x` 47h avg), `*-law-*-daily-cap` (Sev 1, `>= 25 GB/24h`)
- **Table:** `Usage` (`IsBillable == true`)

## 1. Identify the Spiking Table (`DataType`)

Check the `DataType` dimension in the alert payload, or run:

```kusto
Usage
| where TimeGenerated > ago(24h) and IsBillable == true
| summarize BillableGB = round(sum(Quantity) / 1024.0, 2) by DataType, bin(TimeGenerated, 1h)
| order by TimeGenerated desc, BillableGB desc
```

## 2. Pinpoint the Source Resource

Replace `<SpikingTable>` (for example, `ContainerAppConsoleLogs_CL`, `AppTraces`, or `AzureDiagnostics`) with the table found above:

```kusto
<SpikingTable>
| where TimeGenerated > ago(2h)
| summarize VolumeMB = round(sum(_BilledSize) / 1048576.0, 2), RowCount = count() by _ResourceId
| order by VolumeMB desc
| take 20
```

## 3. Sample the Noisiest Log Pattern

```kusto
<SpikingTable>
| where TimeGenerated > ago(1h) and _ResourceId == "<top-resource-id>"
| summarize Count = count() by bin(TimeGenerated, 5m), Level = column_ifexists("Level", ""), Message = substring(tostring(column_ifexists("Log_s", column_ifexists("Message", ""))), 0, 120)
| order by Count desc
| take 20
```

## 4. Mitigate Cost Exposure

1. **Application fix:** Lower verbose log levels (for example, `Debug`/`Trace` left enabled in prod) or fix tight retry loops.
2. **Switch noisy tables to Basic tier** (when interactive KQL/alerting isn't required on raw rows) or apply **DCR ingestion-time transformations** to drop debug rows before billing.
3. **Emergency guardrail:** Set or lower the workspace daily cap if runaway ingestion threatens the monthly budget:

```bash
az monitor log-analytics workspace update \
  --resource-group <rg> \
  --workspace-name <law-name> \
  --quota <daily-cap-gb>
```

> **Note:** Setting a hard workspace daily cap pauses ingestion once reached—use only when protecting budget outweighs temporary blind spots.
