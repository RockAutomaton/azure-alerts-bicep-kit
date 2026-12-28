metadata name = 'Azure Monitor Alerts Overview Workbook'
metadata description = 'Deploys a shared Azure Monitor Workbook summarizing active alerts by severity (Resource Graph) and top billable Log Analytics tables (KQL).'

targetScope = 'resourceGroup'

import { tagsMap } from '../types/alert-types.bicep'

@description('Prefix used to deterministically generate the workbook GUID name.')
param namePrefix string

@description('Azure region where the workbook resource is deployed.')
param location string = resourceGroup().location

@description('Display name shown in the Azure Monitor Workbooks gallery.')
param displayName string = '${namePrefix} Alerts Overview'

@description('Linked source resource ID (for example, Log Analytics workspace ID) or "azure monitor".')
param sourceResourceId string = 'azure monitor'

@description('Tags applied to the workbook resource.')
param tags tagsMap = {}

// Azure Monitor Workbooks require a GUID resource name.
var workbookResourceName = guid(resourceGroup().id, namePrefix, 'alerts-overview-workbook')

resource workbook 'Microsoft.Insights/workbooks@2023-06-01' = {
  name: workbookResourceName
  location: location
  kind: 'shared'
  tags: tags
  properties: {
    displayName: displayName
    category: 'workbook'
    sourceId: sourceResourceId
    serializedData: loadTextContent('../dashboards/alerts-overview.workbook.json')
  }
}

@description('Resource ID of the deployed Azure Monitor Workbook.')
output id string = workbook.id

@description('GUID resource name of the deployed Azure Monitor Workbook.')
output name string = workbook.name
