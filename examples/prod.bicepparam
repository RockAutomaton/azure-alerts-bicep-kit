using '../main.bicep'

// Production two-tier routing showcasing all 14 AMBA-aligned alert packs, maintenance suppression, and workbook.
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

param appServices = [
  {
    siteResourceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.Web/sites/app-orders-web'
    appServicePlanId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.Web/serverfarms/asp-orders-prod'
    name: 'web'
    http5xxThreshold: 10
    responseTimeThresholdSec: 3
    planCpuThresholdPercent: 80
    planMemoryThresholdPercent: 85
  }
]

param sqlDatabases = [
  {
    databaseId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.Sql/servers/sql-orders-prod/databases/sqldb-orders'
    name: 'orders-db'
    cpuThresholdPercent: 85
    dtuThresholdPercent: 0
    storageThresholdPercent: 85
    deadlockThreshold: 1
    failedConnectionsThreshold: 5
  }
]

param postgresFlexibleServers = [
  {
    serverId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.DBforPostgreSQL/flexibleServers/pg-orders-prod'
    name: 'orders-pg'
    cpuThresholdPercent: 85
    memoryThresholdPercent: 85
    storageThresholdPercent: 85
    iopsThresholdPercent: 85
    activeConnectionsThreshold: 150
  }
]

param storageAccounts = [
  {
    storageAccountId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.Storage/storageAccounts/stordersprod001'
    name: 'orders-st'
    minAvailabilityPercent: 99
    e2eLatencyThresholdMs: 1000
    errorTransactionsThreshold: 10
  }
]

param keyVaults = [
  {
    vaultId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.KeyVault/vaults/kv-orders-prod'
    name: 'orders-kv'
    minAvailabilityPercent: 99
    saturationThresholdPercent: 75
    latencyThresholdMs: 1000
  }
]

param cosmosDbAccounts = [
  {
    accountId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.DocumentDB/databaseAccounts/cosmos-orders-prod'
    name: 'orders-cosmos'
    normalizedRuThresholdPercent: 85
    throttled429Threshold: 10
    serverLatencyThresholdMs: 50
  }
]

param aksClusters = [
  {
    clusterId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.ContainerService/managedClusters/aks-orders-prod'
    name: 'orders-aks'
    nodeCpuThresholdPercent: 85
    nodeMemoryThresholdPercent: 85
    nodeDiskThresholdPercent: 85
    unhealthyPodsThreshold: 1
  }
]

param healthAlerts = {
  serviceHealthEnabled: true
  resourceHealthEnabled: true
  resourceHealthScopeId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod'
}

param applicationGateways = [
  {
    gatewayId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.Network/applicationGateways/agw-orders-prod'
    name: 'orders-agw'
    unhealthyHostThreshold: 1
    http5xxThreshold: 10
    failedRequestsThreshold: 10
  }
]

param redisCaches = [
  {
    cacheId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.Cache/redis/redis-orders-prod'
    name: 'orders-redis'
    usedMemoryThresholdPercent: 85
    serverLoadThresholdPercent: 80
    connectedClientsThreshold: 500
  }
]

param virtualMachines = [
  {
    vmId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.Compute/virtualMachines/vm-orders-batch-01'
    name: 'batch-01'
    cpuThresholdPercent: 85
    minAvailableMemoryMb: 512
    osDiskQueueDepthThreshold: 32
  }
]

param maintenanceWindows = [
  {
    name: 'orders-prod-weekly-patching'
    description: 'Suppress alert notifications during Sunday patching window (01:00-04:00 UTC).'
    scopes: [
      '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod'
    ]
    timeZone: 'UTC'
    daysOfWeek: [
      'Sunday'
    ]
    startTime: '01:00:00'
    endTime: '04:00:00'
    enabled: true
  }
]

param workbook = {
  enabled: true
  displayName: 'Orders Prod — Alerts & Ingestion Overview'
  location: 'eastus2'
}
