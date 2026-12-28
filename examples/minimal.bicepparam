using '../main.bicep'

// Minimal single-tier deployment using opinionated defaults.
param workloadName = 'orders'
param environment = 'dev'

param criticalEmailAddresses = [
  'oncall@example.invalid'
]

param containerApps = [
  {
    resourceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-dev/providers/Microsoft.App/containerApps/ca-orders-api'
  }
]

param serviceBusNamespaces = [
  {
    namespaceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-dev/providers/Microsoft.ServiceBus/namespaces/sb-orders-dev'
  }
]

param logAnalyticsWorkspaces = [
  {
    workspaceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-dev/providers/Microsoft.OperationalInsights/workspaces/law-orders-dev'
  }
]
