// Workshop VMs for "Claude Code in der Praxis".
// Deployed by deploy.sh as a deployment stack into rg-claude-workshop.
// One VNet + NSG, then N Ubuntu VMs (AVM module), each with its own public IP + DNS name.

targetScope = 'resourceGroup'

@description('Total number of VMs to create (participants + 1 for the trainer). VM 00 is the trainer VM.')
@minValue(1)
@maxValue(40)
param vmCount int

@description('Azure region. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Short prefix used in resource names and DNS labels.')
@maxLength(12)
param namePrefix string = 'claude'

@description('VM size.')
param vmSize string = 'Standard_D2s_v5'

@description('Linux admin user (same on every VM).')
param adminUsername string = 'dev'

@description('Secure object of the form { values: [ "pw-vm00", "pw-vm01", ... ] }. Must contain vmCount entries.')
@secure()
param adminPasswords object

@description('Secure object { values: [ ... ] } with the PostgreSQL password per VM (role = adminUsername). Must contain vmCount entries.')
@secure()
param pgPasswords object

@description('Login (email) of the starter app demo user, same on all VMs.')
param demoUserEmail string = 'demo@example.com'

@description('Secure object { demoUserPasswords: [ one per VM ], betterAuthSecrets: [ one per VM ] } for the starter app (better-auth), written to ~/starter/.env.')
@secure()
param appSecrets object

@description('Git repository whose starter/ folder is copied to ~/starter on every VM (must be public).')
param starterRepoUrl string = 'https://github.com/rstropek/2026-claude-ws.git'

@description('Branch or tag of starterRepoUrl to use.')
param starterRef string = 'main'

@description('OS disk size in GB.')
param osDiskSizeGB int = 64

@description('Inbound TCP ports opened to the internet on every VM.')
param openPorts array = [
  22
  80
  443
  8443
  8081
  8080
  18888
  5432
]

var suffix = take(uniqueString(resourceGroup().id), 6)
var dnsLabels = [for i in range(0, vmCount): '${namePrefix}-${padLeft(i, 2, '0')}-${suffix}']
var cloudInit = replace(
  replace(loadTextContent('cloud-init.yaml'), '__ADMIN_USER__', adminUsername),
  '__MITM_SCRIPT_B64__',
  loadFileAsBase64('../demos/mitmproxy/claude-via-mitmproxy.sh')
)

module nsg 'br/public:avm/res/network/network-security-group:0.5.4' = {
  name: 'nsg'
  params: {
    name: 'nsg-${namePrefix}-workshop'
    location: location
    enableTelemetry: false
    securityRules: [
      for (port, i) in openPorts: {
        name: 'allow-tcp-${port}'
        properties: {
          priority: 100 + i * 10
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: 'Internet'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: string(port)
        }
      }
    ]
  }
}

module vnet 'br/public:avm/res/network/virtual-network:0.10.2' = {
  name: 'vnet'
  params: {
    name: 'vnet-${namePrefix}-workshop'
    location: location
    enableTelemetry: false
    addressPrefixes: [
      '10.42.0.0/16'
    ]
    subnets: [
      {
        name: 'snet-vms'
        addressPrefix: '10.42.0.0/24'
        networkSecurityGroupResourceId: nsg.outputs.resourceId
      }
    ]
  }
}

module vms 'br/public:avm/res/compute/virtual-machine:0.23.0' = [
  for i in range(0, vmCount): {
    name: 'vm-${padLeft(i, 2, '0')}'
    params: {
      name: 'vm-${namePrefix}-${padLeft(i, 2, '0')}'
      location: location
      enableTelemetry: false
      availabilityZone: -1
      osType: 'Linux'
      vmSize: vmSize
      adminUsername: adminUsername
      adminPassword: adminPasswords.values[i]
      disablePasswordAuthentication: false
      imageReference: {
        publisher: 'Canonical'
        offer: 'ubuntu-24_04-lts'
        sku: 'server'
        version: 'latest'
      }
      osDisk: {
        diskSizeGB: osDiskSizeGB
        caching: 'ReadWrite'
        deleteOption: 'Delete'
        managedDisk: {
          storageAccountType: 'Premium_LRS'
        }
      }
      // Note: customData is not a secure parameter. The PG/code-server/demo-app secrets are
      // therefore visible to readers of the RG's deployment history (acceptable for the workshop).
      bootDiagnostics: true // managed storage, enables serial console / boot screenshot for troubleshooting
      customData: reduce(
        [
          { key: '__PG_PASSWORD__', value: pgPasswords.values[i] }
          { key: '__CODE_PASSWORD__', value: adminPasswords.values[i] }
          { key: '__FQDN__', value: '${dnsLabels[i]}.${location}.cloudapp.azure.com' }
          { key: '__DEMO_USER_EMAIL__', value: demoUserEmail }
          { key: '__DEMO_USER_PASSWORD__', value: appSecrets.demoUserPasswords[i] }
          { key: '__BETTER_AUTH_SECRET__', value: appSecrets.betterAuthSecrets[i] }
          { key: '__STARTER_REPO__', value: starterRepoUrl }
          { key: '__STARTER_REF__', value: starterRef }
        ],
        cloudInit,
        (text, r) => replace(string(text), r.key, r.value)
      )
      nicConfigurations: [
        {
          nicSuffix: '-nic'
          deleteOption: 'Delete'
          enableAcceleratedNetworking: true
          ipConfigurations: [
            {
              name: 'ipconfig1'
              subnetResourceId: vnet.outputs.subnetResourceIds[0]
              pipConfiguration: {
                publicIpNameSuffix: '-pip'
                skuName: 'Standard'
                publicIPAllocationMethod: 'Static'
                dnsSettings: {
                  domainNameLabel: dnsLabels[i]
                }
              }
            }
          ]
        }
      ]
    }
  }
]

output vms array = [
  for i in range(0, vmCount): {
    name: vms[i].outputs.name
    fqdn: '${dnsLabels[i]}.${location}.cloudapp.azure.com'
  }
]
