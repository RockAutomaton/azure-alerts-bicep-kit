metadata name = 'Virtual Machine Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for Azure Virtual Machines (CPU percentage, available memory bytes, and OS disk queue depth).'

targetScope = 'resourceGroup'

import { virtualMachineConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('Virtual Machine target configuration and threshold overrides.')
param config virtualMachineConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all Virtual Machine alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var vmName = config.?name ?? last(split(config.vmId, '/'))
var cpuThreshold = config.?cpuThresholdPercent ?? 85
var minAvailableMemoryMb = config.?minAvailableMemoryMb ?? 512
var minAvailableMemoryBytes = minAvailableMemoryMb * 1048576
var osDiskQueueThreshold = config.?osDiskQueueDepthThreshold ?? 32

resource cpuAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-vm-${vmName}-cpu-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average CPU percentage for Virtual Machine ${vmName} exceeded ${cpuThreshold}% over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.vmId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'VmCpuHigh'
          metricNamespace: 'Microsoft.Compute/virtualMachines'
          metricName: 'Percentage CPU'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: cpuThreshold
        }
      ]
    }
    actions: [
      {
        actionGroupId: warningActionGroupId
      }
    ]
  }
}

resource availableMemoryAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (minAvailableMemoryMb > 0) {
  name: '${namePrefix}-vm-${vmName}-mem-low'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average available memory for Virtual Machine ${vmName} dropped below ${minAvailableMemoryMb} MiB over 5 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.vmId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'VmAvailableMemoryLow'
          metricNamespace: 'Microsoft.Compute/virtualMachines'
          metricName: 'Available Memory Bytes'
          timeAggregation: 'Average'
          operator: 'LessThan'
          threshold: minAvailableMemoryBytes
        }
      ]
    }
    actions: [
      {
        actionGroupId: criticalActionGroupId
      }
    ]
  }
}

resource osDiskQueueAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (osDiskQueueThreshold > 0) {
  name: '${namePrefix}-vm-${vmName}-disk-queue'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average OS disk queue depth for Virtual Machine ${vmName} exceeded ${osDiskQueueThreshold} over 15 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.vmId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'VmOsDiskQueueHigh'
          metricNamespace: 'Microsoft.Compute/virtualMachines'
          metricName: 'OS Disk Queue Depth'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: osDiskQueueThreshold
        }
      ]
    }
    actions: [
      {
        actionGroupId: warningActionGroupId
      }
    ]
  }
}

@description('Resource ID of the VM CPU alert rule.')
output cpuAlertId string = cpuAlert.id

@description('Resource ID of the VM low available memory alert rule, or empty string if disabled.')
output availableMemoryAlertId string = minAvailableMemoryMb > 0 ? availableMemoryAlert.id : ''

@description('Resource ID of the VM OS disk queue depth alert rule, or empty string if disabled.')
output osDiskQueueAlertId string = osDiskQueueThreshold > 0 ? osDiskQueueAlert.id : ''
