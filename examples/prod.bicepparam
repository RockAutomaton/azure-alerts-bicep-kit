using '../main.bicep'

// Production two-tier routing with custom thresholds for API, worker, Service Bus, and Log Analytics.
param workloadName = 'orders'
param environment = 'prod'
param location = 'eastus2'
param alertsEnabled = true

param tags = {
  costCenter: 'platform-ops'
  owner: 'sre-team'
}

param criticalEmailAddresses = [
  'oncall-primary@example.invalid'
  'incident-command@example.invalid'
]

param warningEmailAddresses = [
  'platform-warnings@example.invalid'
]

param criticalWebhookReceivers = [
  {
    name: 'pagerduty-critical'
    serviceUri: 'https://hooks.example.invalid/pagerduty/critical'
    useCommonAlertSchema: true
  }
]

param warningWebhookReceivers = [
  {
    name: 'slack-warnings'
    serviceUri: 'https://hooks.example.invalid/slack/azure-alerts-warn'
    useCommonAlertSchema: true
  }
]

param criticalSmsReceivers = [
  {
    name: 'oncall-sms'
    countryCode: '1'
    phoneNumber: '5550100100'
  }
]

param armRoleReceivers = [
  {
    name: 'monitoring-contributor'
    // Built-in Monitoring Contributor role ID
    roleId: '749f88d5-cbae-40b8-bcfc-e573ddc772fa'
    useCommonAlertSchema: true
  }
]

param containerApps = [
  {
    resourceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.App/containerApps/ca-orders-api'
    name: 'api'
    cpuThresholdPercent: 80
    memoryThresholdPercent: 80
    restartCountThreshold: 2
    http5xxThreshold: 5
    minReplicasThreshold: 2
  }
  {
    resourceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.App/containerApps/ca-orders-worker'
    name: 'worker'
    cpuThresholdPercent: 85
    memoryThresholdPercent: 85
    restartCountThreshold: 3
    // Non-HTTP background worker: disable HTTP 5xx alert
    http5xxThreshold: 0
    minReplicasThreshold: 1
  }
]

param serviceBusNamespaces = [
  {
    namespaceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.ServiceBus/namespaces/sb-orders-prod'
    name: 'orders-sb'
    dlqWarningThreshold: 1
    dlqCriticalThreshold: 25
    entityNames: [
      'orders-inbound'
      'payments-events'
    ]
    serverErrorsThreshold: 3
    throttledRequestsThreshold: 15
  }
]

param logAnalyticsWorkspaces = [
  {
    workspaceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.OperationalInsights/workspaces/law-orders-prod'
    workspaceLocation: 'eastus2'
    name: 'orders-law'
    spikeMultiplier: 3
    minSpikeHourlyMb: 512
    dailyCapGb: 50
    skipQueryValidation: true
  }
]
