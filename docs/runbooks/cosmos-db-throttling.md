# Runbook: Cosmos DB HTTP 429 Throttling

- **Alerts:** `*-cosmos-*-http-429` (Sev 1, `>= 10` in 5m), `*-cosmos-*-ru-high` (Sev 2, `>= 85%`)
- **Metrics:** `TotalRequests` (`StatusCode = 429`), `NormalizedRUConsumption` (`CollectionName`)

## 1. Identify Hot Partitions vs. Under-Provisioned Throughput

Check whether `NormalizedRUConsumption` hits ~100% on a **single** physical partition (hot key) or across **all** partitions (insufficient RU/s):

```kusto
AzureMetrics
| where TimeGenerated > ago(1h)
  and ResourceProvider == "MICROSOFT.DOCUMENTDB"
  and MetricName == "NormalizedRUConsumption"
| summarize MaxRU = max(Maximum), AvgRU = round(avg(Average), 1) by bin(TimeGenerated, 5m)
| order by TimeGenerated desc
```

If diagnostic logs (`PartitionKeyRUConsumption` / `DataPlaneRequests`) are enabled:

```kusto
CDBDataPlaneRequests
| where TimeGenerated > ago(30m) and StatusCode == 429
| summarize ThrottledCount = count(), TotalRU = sum(RequestCharge) by DatabaseName, CollectionName, OperationName, PartitionId
| order by ThrottledCount desc
| take 20
```

## 2. Mitigate

- **Uniform saturation across partitions:** Raise autoscale max RU/s (or manual RU/s) temporarily on the affected database/container to restore SLA:

```bash
az cosmosdb sql container throughput update \
  --resource-group <rg> \
  --account-name <account-name> \
  --database-name <db-name> \
  --name <container-name> \
  --max-throughput <new-max-ru>
```

- **Single hot partition:** Raising RU/s only helps up to the per-partition limit (10,000 RU/s). Fix the traffic skew (hot tenant, timestamp key, or unbounded cross-partition scan) and consider hierarchical partition keys or caching hot reads in Redis.
- **Burst retries:** Confirm application SDK retry options honor `x-ms-retry-after-ms` with jittered backoff.

## 3. Follow-Up

- Review expensive queries (`RequestCharge`) and indexing policies.
- Scale autoscale max RU/s back down once the root cause or spike clears.
