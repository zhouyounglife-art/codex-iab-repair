#requires -Version 5.1
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Inspect')]
param(
    [Parameter(ParameterSetName = 'Apply', Mandatory)]
    [switch] $Apply,

    # Inspect a test junction without making it an eligible write target.
    [Parameter(ParameterSetName = 'Inspect')]
    [string] $InspectPath
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'This script requires Windows.' }

function Get-HomeCheck([string] $Path) {
    $result = [ordered]@{ State = 'Skipped'; Reason = ''; TargetPath = $null }
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        $result.Reason = 'The selected home directory does not exist.'
        return [pscustomobject]$result
    }
    $entry = Get-Item -Force -LiteralPath $Path
    if ($entry.LinkType -ne 'Junction') {
        $result.Reason = 'The selected home directory is not a junction.'
        return [pscustomobject]$result
    }
    $targets = @($entry.Target)
    if ($targets.Count -ne 1 -or $targets[0] -notmatch '^[A-Za-z]:[\\/]') {
        $result.Reason = 'The junction does not name a single local drive path.'
        return [pscustomobject]$result
    }
    if (-not (Test-Path -LiteralPath $targets[0] -PathType Container)) {
        $result.Reason = 'The junction target is unavailable.'
        return [pscustomobject]$result
    }
    $dir = Get-Item -Force -LiteralPath $targets[0]
    if ($null -eq $dir.Parent) {
        $result.Reason = 'The target is a drive root.'
        return [pscustomobject]$result
    }
    for ($ancestor = $dir; $null -ne $ancestor; $ancestor = $ancestor.Parent) {
        if ($ancestor.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            $result.Reason = 'The target path contains another reparse point.'
            return [pscustomobject]$result
        }
    }
    $configPath = Join-Path $dir.FullName 'config.toml'
    if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
        $result.Reason = 'The target has no existing Codex configuration.'
        return [pscustomobject]$result
    }
    if ((Get-Item -Force -LiteralPath $configPath).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        $result.Reason = 'The configuration file is a reparse point.'
        return [pscustomobject]$result
    }
    $result.TargetPath = $dir.FullName
    foreach ($scope in 'Machine', 'Process', 'User') {
        $value = [Environment]::GetEnvironmentVariable('CODEX_HOME', $scope)
        if ([string]::IsNullOrEmpty($value)) { continue }
        if ($value.TrimEnd('\','/') -ieq $dir.FullName) {
            if ($scope -eq 'User') {
                $result.State = 'AlreadyCanonical'
                $result.Reason = 'The user setting already names the real data directory.'
                return [pscustomobject]$result
            }
            continue
        }
        if ($scope -eq 'Process' -and $value.TrimEnd('\','/') -ieq $entry.FullName) { continue }
        $result.Reason = "An existing $scope setting selects a different path."
        return [pscustomobject]$result
    }
    $result.State = 'Eligible'
    $result.Reason = 'A verified local junction target can be used directly.'
    return [pscustomobject]$result
}

$defaultPath = Join-Path ([Environment]::GetFolderPath('UserProfile')) '.codex'
$checkPath = if ($PSBoundParameters.ContainsKey('InspectPath')) { $InspectPath } else { $defaultPath }
$check = Get-HomeCheck $checkPath
if ($Apply -and $check.State -eq 'Eligible' -and
    $PSCmdlet.ShouldProcess('current Windows user', 'Set CODEX_HOME to the verified existing data directory')) {
    $fresh = Get-HomeCheck $defaultPath
    if ($fresh.State -ne 'Eligible' -or $fresh.TargetPath -ne $check.TargetPath) {
        throw 'The configuration changed during inspection. Run the check again.'
    }
    [Environment]::SetEnvironmentVariable('CODEX_HOME', $fresh.TargetPath, 'User')
    if ([Environment]::GetEnvironmentVariable('CODEX_HOME', 'User') -ne $fresh.TargetPath) {
        throw 'The user setting could not be verified.'
    }
    $check.State = 'Applied'
    $check.Reason = 'The previously unset user setting now names the existing data directory. Restart Codex when ready.'
}
$check | Select-Object State, Reason
