metadata name = 'AKS Managed Cluster Metric Alerts'
metadata description = 'Deploys opinionated Azure Monitor metric alerts for AKS clusters (node CPU, working-set memory, and disk usage split by nodepool; Failed/Pending pod counts without the retiring pod dimension).'

targetScope = 'resourceGroup'

import { aksClusterConfig, tagsMap } from '../types/alert-types.bicep'

@description('Prefix applied to generated alert rule names.')
param namePrefix string

@description('AKS cluster target configuration and threshold overrides.')
param config aksClusterConfig

@description('Action Group resource ID notified for Sev 1 (critical) alerts.')
param criticalActionGroupId string

@description('Action Group resource ID notified for Sev 2 (warning) alerts.')
param warningActionGroupId string

@description('Enable or disable all AKS alert rules deployed by this module.')
param enabled bool = true

@description('Tags applied to all alert rules.')
param tags tagsMap = {}

var aksName = config.?name ?? last(split(config.clusterId, '/'))
var nodeCpuThreshold = config.?nodeCpuThresholdPercent ?? 85
var nodeMemoryThreshold = config.?nodeMemoryThresholdPercent ?? 85
var nodeDiskThreshold = config.?nodeDiskThresholdPercent ?? 85
var unhealthyPodsThreshold = config.?unhealthyPodsThreshold ?? 1

resource nodeCpuAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-aks-${aksName}-node-cpu'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average node CPU usage for AKS cluster ${aksName} exceeded ${nodeCpuThreshold}% in a nodepool over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.clusterId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AksNodeCpuHigh'
          metricNamespace: 'Microsoft.ContainerService/managedClusters'
          metricName: 'node_cpu_usage_percentage'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: nodeCpuThreshold
          dimensions: [
            {
              name: 'nodepool'
              operator: 'Include'
              values: [
                '*'
              ]
            }
          ]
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

resource nodeMemoryAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-aks-${aksName}-node-mem'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average node working-set memory usage for AKS cluster ${aksName} exceeded ${nodeMemoryThreshold}% in a nodepool over 5 minutes.'
    severity: 2
    enabled: enabled
    scopes: [
      config.clusterId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AksNodeMemoryHigh'
          metricNamespace: 'Microsoft.ContainerService/managedClusters'
          metricName: 'node_memory_working_set_percentage'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: nodeMemoryThreshold
          dimensions: [
            {
              name: 'nodepool'
              operator: 'Include'
              values: [
                '*'
              ]
            }
          ]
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

resource nodeDiskAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-aks-${aksName}-node-disk'
  location: 'global'
  tags: tags
  properties: {
    description: 'Average node disk usage for AKS cluster ${aksName} exceeded ${nodeDiskThreshold}% in a nodepool over 15 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.clusterId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AksNodeDiskHigh'
          metricNamespace: 'Microsoft.ContainerService/managedClusters'
          metricName: 'node_disk_usage_percentage'
          timeAggregation: 'Average'
          operator: 'GreaterThan'
          threshold: nodeDiskThreshold
          dimensions: [
            {
              name: 'nodepool'
              operator: 'Include'
              values: [
                '*'
              ]
            }
          ]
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

resource unhealthyPodsAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (unhealthyPodsThreshold > 0) {
  name: '${namePrefix}-aks-${aksName}-pods-unhealthy'
  location: 'global'
  tags: tags
  properties: {
    description: 'AKS cluster ${aksName} has at least ${unhealthyPodsThreshold} pod(s) stuck in Failed or Pending phase over 15 minutes.'
    severity: 1
    enabled: enabled
    scopes: [
      config.clusterId
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'AksUnhealthyPods'
          metricNamespace: 'Microsoft.ContainerService/managedClusters'
          metricName: 'kube_pod_status_phase'
          timeAggregation: 'Average'
          operator: 'GreaterThanOrEqual'
          threshold: unhealthyPodsThreshold
          // Filter only on phase (avoid the retiring 'pod' dimension).
          dimensions: [
            {
              name: 'phase'
              operator: 'Include'
              values: [
                'Failed'
                'Pending'
              ]
            }
          ]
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

@description('Resource ID of the AKS node CPU alert rule.')
output nodeCpuAlertId string = nodeCpuAlert.id

@description('Resource ID of the AKS node memory alert rule.')
output nodeMemoryAlertId string = nodeMemoryAlert.id

@description('Resource ID of the AKS node disk alert rule.')
output nodeDiskAlertId string = nodeDiskAlert.id

@description('Resource ID of the AKS unhealthy pods alert rule, or empty string if disabled.')
output unhealthyPodsAlertId string = unhealthyPodsThreshold > 0 ? unhealthyPodsAlert.id : ''
