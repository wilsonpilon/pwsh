#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Position=0)]
    [ValidateSet('restore','help')]
    [string]$Command='help',

    [string]$Backup,

    [ValidateSet('All','Edge','Chrome','Vivaldi')]
    [string]$Browser='All',

    [string]$Profile
)

Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$Script:AppName='BrowserProfileSync'
$Script:Version='0.3.0.1'

function Write-BpsHeader {
    Write-Host ''
    Write-Host "$Script:AppName $Script:Version" -ForegroundColor Cyan
    Write-Host ('='*60) -ForegroundColor DarkGray
    Write-Host ''
}

function Write-BpsCheck {
    param(
        [string]$Name,
        [ValidateSet('PASS','WARN','FAIL','INFO')][string]$Result,
        [string]$Detail=''
    )
    $color=switch($Result){
        'PASS'{'Green'}
        'WARN'{'Yellow'}
        'FAIL'{'Red'}
        'INFO'{'Cyan'}
    }
    Write-Host ('{0,-40}' -f $Name) -NoNewline
    Write-Host ('{0,-8}' -f "[$Result]") -ForegroundColor $color
    if(-not [string]::IsNullOrWhiteSpace($Detail)){
        Write-Host (' '*42+$Detail) -ForegroundColor DarkGray
    }
}

function Format-BpsSize {
    param([int64]$Bytes)
    if($Bytes-ge 1GB){return '{0:N2} GB' -f ($Bytes/1GB)}
    if($Bytes-ge 1MB){return '{0:N2} MB' -f ($Bytes/1MB)}
    if($Bytes-ge 1KB){return '{0:N2} KB' -f ($Bytes/1KB)}
    return "$Bytes B"
}

function Get-BpsBrowserDefinition {
    param([ValidateSet('Edge','Chrome','Vivaldi')][string]$Key)
    $local=[Environment]::GetFolderPath('LocalApplicationData')
    switch($Key){
        'Edge' {
            return [pscustomobject]@{
                Key='Edge'; ManifestName='Microsoft Edge'; Process='msedge'
                UserData=(Join-Path $local 'Microsoft\Edge\User Data')
            }
        }
        'Chrome' {
            return [pscustomobject]@{
                Key='Chrome'; ManifestName='Google Chrome'; Process='chrome'
                UserData=(Join-Path $local 'Google\Chrome\User Data')
            }
        }
        'Vivaldi' {
            return [pscustomobject]@{
                Key='Vivaldi'; ManifestName='Vivaldi'; Process='vivaldi'
                UserData=(Join-Path $local 'Vivaldi\User Data')
            }
        }
    }
}

function Get-BpsSelectedDefinitions {
    if($Browser-eq'All'){
        return @(
            Get-BpsBrowserDefinition Edge
            Get-BpsBrowserDefinition Chrome
            Get-BpsBrowserDefinition Vivaldi
        )
    }
    return @(Get-BpsBrowserDefinition $Browser)
}

function Resolve-BpsBackupItemPath {
    param($Manifest,$Item,[string]$CurrentBackupRoot)
    $target=[string]$Item.Target
    if([string]::IsNullOrWhiteSpace($target)){$target=[string]$Item.Destination}
    if([string]::IsNullOrWhiteSpace($target)){return $null}
    $recorded=[string]$Manifest.BackupRoot
    if(-not [string]::IsNullOrWhiteSpace($recorded)-and $target.StartsWith($recorded,[StringComparison]::OrdinalIgnoreCase)){
        $relative=$target.Substring($recorded.Length).TrimStart('\','/')
        return (Join-Path $CurrentBackupRoot $relative)
    }
    return $target
}

function Invoke-BpsRestorePreview {
    Write-BpsHeader
    Write-Host 'Restore preview'
    Write-Host '---------------' -ForegroundColor DarkGray

    if([string]::IsNullOrWhiteSpace($Backup)){
        Write-BpsCheck 'Restore' 'FAIL' 'Use -Backup <backup-folder>.'
        return 70
    }
    if(-not(Test-Path -LiteralPath $Backup -PathType Container)){
        Write-BpsCheck 'Restore' 'FAIL' "Backup folder does not exist: $Backup"
        return 71
    }
    if(-not [string]::IsNullOrWhiteSpace($Profile)-and $Browser-eq'All'){
        Write-BpsCheck 'Selection' 'FAIL' '-Profile requires one explicit -Browser.'
        return 72
    }

    $root=(Resolve-Path -LiteralPath $Backup).Path
    $manifestPath=Join-Path $root 'manifest.json'
    if(-not(Test-Path -LiteralPath $manifestPath -PathType Leaf)){
        Write-BpsCheck 'Manifest' 'FAIL' 'manifest.json not found.'
        return 73
    }

    $manifest=Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8|ConvertFrom-Json
    if([string]$manifest.Status-ne'Complete'){
        Write-BpsCheck 'Manifest' 'FAIL' "Backup status is not Complete: $($manifest.Status)"
        return 74
    }

    Write-BpsCheck 'Mode' 'INFO' 'DRY-RUN ONLY - no profile data will be modified.'
    Write-BpsCheck 'Backup' 'PASS' $root
    Write-BpsCheck 'Backup version' 'INFO' ([string]$manifest.ApplicationVersion)
    Write-BpsCheck 'Integrity' 'INFO' ([string]$manifest.Verification)
    Write-BpsCheck 'Browser selection' 'INFO' $Browser
    Write-BpsCheck 'Profile selection' 'INFO' $(if([string]::IsNullOrWhiteSpace($Profile)){'All profiles in selected browser(s)'}else{$Profile})

    $definitions=@(Get-BpsSelectedDefinitions)
    $running=@()
    foreach($definition in $definitions){
        $processes=@(Get-Process -Name $definition.Process -ErrorAction SilentlyContinue)
        if($processes.Count){
            $running+=[pscustomobject]@{Name=$definition.ManifestName;Count=$processes.Count}
        }
    }
    if($running.Count){
        Write-BpsCheck 'Restore readiness' 'WARN' 'BLOCKED: selected browser processes are running.'
        foreach($entry in $running){
            Write-BpsCheck "  $($entry.Name)" 'INFO' "$($entry.Count) process(es)"
        }
    }else{
        Write-BpsCheck 'Restore readiness' 'PASS' 'READY for a future applied restore.'
    }

    $selected=@()
    foreach($definition in $definitions){
        $browserItems=@($manifest.Items|Where-Object{[string]$_.Browser-eq$definition.ManifestName})
        if(-not [string]::IsNullOrWhiteSpace($Profile)){
            $browserItems=@($browserItems|Where-Object{[string]$_.Profile-eq$Profile})
        }
        foreach($item in $browserItems){
            if([string]::IsNullOrWhiteSpace([string]$item.Profile)){
                if(-not [string]::IsNullOrWhiteSpace($Profile)){continue}
                $destination=Join-Path $definition.UserData ([string]$item.Item)
            }else{
                $destination=Join-Path $definition.UserData (Join-Path ([string]$item.Profile) ([string]$item.Item))
            }
            $source=Resolve-BpsBackupItemPath -Manifest $manifest -Item $item -CurrentBackupRoot $root
            $friendlyName=$null
            if($item.PSObject.Properties.Name -contains 'FriendlyName'){
                $friendlyName=[string]$item.FriendlyName
            }
            $selected+=[pscustomobject]@{
                Browser=$definition.ManifestName
                Profile=[string]$item.Profile
                FriendlyName=$friendlyName
                Item=[string]$item.Item
                Source=$source
                Destination=$destination
                Files=[int64]$item.Files
                Bytes=[int64]$item.Bytes
            }
        }
    }

    if(-not $selected.Count){
        Write-BpsCheck 'Selection' 'FAIL' 'No manifest items match the requested browser/profile.'
        return 75
    }

    Write-Host ''
    Write-Host 'Restore plan'
    Write-Host '------------' -ForegroundColor DarkGray
    $groups=$selected|Group-Object Browser,Profile
    foreach($group in $groups){
        $first=$group.Group[0]
        $label=$first.Browser
        if(-not [string]::IsNullOrWhiteSpace($first.Profile)){
            $label+=" / $($first.Profile)"
            if(-not [string]::IsNullOrWhiteSpace($first.FriendlyName)){$label+=" - $($first.FriendlyName)"}
        }else{
            $label+=' / browser metadata'
        }
        $groupBytes=[int64](($group.Group|Measure-Object Bytes -Sum).Sum)
        $groupFiles=[int64](($group.Group|Measure-Object Files -Sum).Sum)
        Write-BpsCheck $label 'INFO' "$groupFiles file(s) | $(Format-BpsSize $groupBytes)"
        foreach($item in $group.Group){
            Write-BpsCheck "  $($item.Item)" 'INFO' $item.Destination
        }
    }

    $totalFiles=[int64](($selected|Measure-Object Files -Sum).Sum)
    $totalBytes=[int64](($selected|Measure-Object Bytes -Sum).Sum)
    Write-Host ''
    Write-BpsCheck 'Items selected' 'INFO' ([string]$selected.Count)
    Write-BpsCheck 'Files planned' 'INFO' ([string]$totalFiles)
    Write-BpsCheck 'Data planned' 'INFO' (Format-BpsSize $totalBytes)
    Write-BpsCheck 'Changes performed' 'PASS' 'NO - dry-run mode.'
    Write-BpsCheck 'Local State policy' 'INFO' $(if([string]::IsNullOrWhiteSpace($Profile)){'Included for whole-browser restore.'}else{'Excluded for single-profile restore.'})
    return 0
}

function Show-BpsHelp {
    Write-BpsHeader
    Write-Host 'Selective restore preview:'
    Write-Host ''
    Write-Host '  restore -Backup <folder> -Browser Vivaldi'
    Write-Host '  restore -Backup <folder> -Browser Edge -Profile "Profile 1"'
    Write-Host '  restore -Backup <folder> -Browser All'
    Write-Host ''
    Write-Host 'Version 0.3.0 is dry-run only and never writes to browser profiles.'
}

try{
    switch($Command){
        'restore' {$code=Invoke-BpsRestorePreview;exit $code}
        'help' {Show-BpsHelp;exit 0}
    }
}catch{
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
