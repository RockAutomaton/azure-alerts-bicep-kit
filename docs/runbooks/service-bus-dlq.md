# Runbook: Service Bus Dead-Letter Queue (DLQ) Depth

- **Alerts:** `*-sb-*-dlq-warn` (Sev 2, `>= 1`), `*-sb-*-dlq-crit` (Sev 1, `>= 50`)
- **Metric:** `DeadletteredMessages` split by `EntityName`

## 1. Confirm Impact & Identify the Entity

Check the `EntityName` dimension in the alert payload, then query queue/subscription DLQ counts:

```bash
# List queues with dead-letter counts
az servicebus queue list \
  --resource-group <rg> \
  --namespace-name <sb-namespace> \
  --query "[?countDetails.deadLetterMessageCount > \`0\`].{name:name, active:countDetails.activeMessageCount, dlq:countDetails.deadLetterMessageCount}" \
  -o table

# List subscriptions on a topic
az servicebus topic subscription list \
  --resource-group <rg> \
  --namespace-name <sb-namespace> \
  --topic-name <topic> \
  --query "[?countDetails.deadLetterMessageCount > \`0\`].{name:name, active:countDetails.activeMessageCount, dlq:countDetails.deadLetterMessageCount}" \
  -o table
```

## 2. Classify `DeadLetterReason`

Peek (do **not** complete/delete yet) a sample of DLQ messages using Azure Portal **Service Bus Explorer** or your replay tool and check `DeadLetterReason` / `DeadLetterErrorDescription`:

| Reason | Typical Cause | Immediate Action |
| :--- | :--- | :--- |
| `MaxDeliveryCountExceeded` | Consumer crashing, timing out, or throwing unhandled exceptions | Inspect consumer logs and deploy fix before replaying. |
| `TTLExpiredException` | Downstream consumer stalled or offline past message TTL | Confirm consumer health and backlog rate before replaying. |
| `HeaderSizeExceeded` / serialization errors | Poison message or schema mismatch | Quarantine bad payloads to Blob Storage for developer inspection. |

## 3. Mitigate & Replay Safely

1. Fix the underlying consumer bug or downstream outage first (avoid replay storms).
2. Replay a **small canary batch** (for example, 5–10 messages) to verify successful processing.
3. Replay remaining DLQ messages gradually while watching `ActiveMessages`, `DeadletteredMessages`, and consumer error rates.
4. For known poison messages, export payloads and remove them from the DLQ so the alert auto-resolves (`autoMitigate: true`).

## 4. Follow-Up

- Verify whether `dlqWarningThreshold` / `dlqCriticalThreshold` or `maxDeliveryCount` needs tuning.
- Add idempotency checks or schema validation at the producer if poison messages recur.
