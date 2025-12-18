#Install-WindowsFeature -name Web-Server -IncludeManagementTools

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SiteName,

    [Parameter(Mandatory = $true)]
    [string]$PhysicalPath,

    [Parameter(Mandatory = $true)]
    [string]$AppPoolName,
    
    [string]$BindingInformation = "*:80:",
    
    [string]$AppPoolRuntimeVersion = "v4.0",
    
    [string]$AppPoolPipelineMode = "Integrated"
)

# Ensure the IISAdministration module is loaded
Import-Module IISAdministration -ErrorAction Stop

Write-Host "Starting IIS website creation process..." -ForegroundColor Cyan

# 1. Create the physical directory if it doesn't exist
if (-not (Test-Path $PhysicalPath)) {
    Write-Host "Creating physical path: $PhysicalPath"
    New-Item -Path $PhysicalPath -ItemType Directory | Out-Null
}
else {
    Write-Host "Physical path already exists: $PhysicalPath"
}

# 2. Create or configure the Application Pool
Write-Host "Creating/Configuring Application Pool: $AppPoolName"
try {
    # Check if App Pool exists, if not create it
    $appPool = Get-IISAppPool -Name $AppPoolName -ErrorAction Stop
    Write-Host "Application Pool '$AppPoolName' already exists. Reconfiguring properties."
}
catch {
    Write-Host "Application Pool '$AppPoolName' does not exist. Creating it."
    $appPool = New-IISAppPool -Name $AppPoolName
}

# Set App Pool properties for robustness (e.g., .NET version, pipeline mode)
$appPool | Set-ItemProperty -Name managedRuntimeVersion -Value $AppPoolRuntimeVersion
$appPool | Set-ItemProperty -Name managedPipelineMode -Value $AppPoolPipelineMode
# Note: In the IISAdministration module, you use Set-ItemProperty for configuration changes, not direct property assignment and Set-Item.

Write-Host "Application Pool $AppPoolName configured."

# 3. Create the website and assign the Application Pool
Write-Host "Creating website: $SiteName with physical path $PhysicalPath and binding $BindingInformation"

try {
    # The New-IISSite cmdlet creates the site and assigns the default application to an application pool
    # We use Start-IISCommitDelay and Stop-IISCommitDelay for efficient configuration changes
    Start-IISCommitDelay
    $newSite = New-IISSite -Name $SiteName -PhysicalPath $PhysicalPath -BindingInformation $BindingInformation -Passthru
    $newSite.Applications["/"].ApplicationPoolName = $AppPoolName
    Stop-IISCommitDelay

    Write-Host "Website '$SiteName' created successfully and assigned to '$AppPoolName' Application Pool!" -ForegroundColor Green

}
catch {
    Write-Error "Failed to create website '$SiteName'. Error: $_"
    Stop-IISCommitDelay
}

# 4. Ensure the App Pool identity has access to the physical path (crucial for robustness)
Write-Host "Ensuring App Pool identity has read access to the physical path..."
# This assumes the default AppPool Identity type (e.g., ApplicationPoolIdentity)
$aclPath = $PhysicalPath
$AppPoolUser = "IIS AppPool\$AppPoolName"
$acl = Get-Acl $aclPath
$accessRule = New-Object System.Security.AccessControl.FileSystemAccessRule($AppPoolUser, "ReadAndExecute, Modify", "ContainerInherit, ObjectInherit", "None", "Allow")
$acl.AddAccessRule($accessRule)
Set-Acl $aclPath $acl

Write-Host "Permissions set successfully." -ForegroundColor Green
Write-Host "Script execution finished." -ForegroundColor Cyan


#.\New-Website.ps1 -SiteName "MyNewWebsite" -PhysicalPath "C:\inetpub\wwwroot\MyNewWebsiteFiles" -AppPoolName "MyCustomAppPool"

