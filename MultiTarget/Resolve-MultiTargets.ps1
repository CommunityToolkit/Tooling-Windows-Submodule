<#
.SYNOPSIS
    Resolves which MultiTargets can be enabled together for a given WinUI major version or UI framework.

.DESCRIPTION
    Each UI framework has its own set of packages (CommunityToolkit.Uwp.*, CommunityToolkit.WinUI.* and CommunityToolkit.Uno.*), made of these MultiTargets:
      - 'uwp' (WinUI 2) -> Uwp packages.
      - 'wasdk' (WinUI 3) -> WinUI packages.
      - 'wasm', 'wpf', 'linuxgtk', 'macos', 'ios' and 'android' (Uno, which uses WinUI 3) -> Uno packages.
    'netstandard' doesn't use a UI framework: it is kept along with 'uwp' and 'wasdk' (and on its own for non-WinUI projects), but not with Uno.
    The 'uwp' and 'wasdk' MultiTargets share the same TargetFrameworks, so they can never be enabled at once.

    The UI framework can be selected explicitly with -UIFramework, which is what packaging should do: it resolves to the MultiTargets of exactly one set of packages.
    Otherwise, the WinUI major version decides: 2 selects 'uwp', 3 selects 'wasdk' together with all the Uno MultiTargets (fine for building and running
    solutions, but they can't be packed together), and 0 selects the non-WinUI projects ('netstandard').

.PARAMETER MultiTargets
    The MultiTargets that were requested. 'all' must have already been expanded.

.PARAMETER ExcludeMultiTargets
    The MultiTargets to exclude.

.PARAMETER WinUIMajorVersion
    The WinUI major version to use. If not specified, it is implied by -UIFramework when that is specified, otherwise
    WinUI 2 is used when only 'uwp' (and optionally 'netstandard') is requested, otherwise WinUI 3.

.PARAMETER UIFramework
    The UI framework to select the MultiTargets of: 'uwp' (WinUI 2), 'winui' (WinUI 3, Windows App SDK), 'uno' (all Uno targets, WinUI 3) or 'none' (non-WinUI, 'netstandard').
    Implies the WinUI major version (2, 3, 3 and 0 respectively), which must match -WinUIMajorVersion if that is also specified.

.OUTPUTS
    An object with the resolved 'MultiTargets', the effective 'WinUIMajorVersion' and the 'UIFrameworks' ('uwp', 'winui' and/or 'uno') the resolved MultiTargets span.
#>
Param (
    [Parameter(Mandatory = $true)]
    [string[]]$MultiTargets,

    [string[]]$ExcludeMultiTargets = @(),

    [Nullable[int]]$WinUIMajorVersion = $null,

    [ValidateSet('none', 'uwp', 'winui', 'uno')]
    [string]$UIFramework
)

# The MultiTargets of each UI framework and the WinUI version they use. 'none' is for non-WinUI projects.
$frameworks = [ordered]@{
    none  = @{ WinUI = 0; Targets = @('netstandard') }
    uwp   = @{ WinUI = 2; Targets = @('uwp') }
    winui = @{ WinUI = 3; Targets = @('wasdk') }
    uno   = @{ WinUI = 3; Targets = @('wasm', 'wpf', 'linuxgtk', 'macos', 'ios', 'android') }
}

# 'netstandard' is not tied to a UI framework: it is kept along with these ones
$withNetstandard = @('uwp', 'winui')

if ($null -ne $WinUIMajorVersion -and $WinUIMajorVersion -notin @(0, 2, 3)) {
    throw "WinUI major version $WinUIMajorVersion is not supported. Use 2 (uwp), 3 (wasdk and Uno), or 0 (non-WinUI)."
}

$requested = @($MultiTargets | Where-Object { $_ -notin $ExcludeMultiTargets })

if ($UIFramework) {
    $impliedVersion = $frameworks[$UIFramework].WinUI

    if ($null -ne $WinUIMajorVersion -and $WinUIMajorVersion -ne $impliedVersion) {
        throw "The '$UIFramework' UI framework uses WinUI $impliedVersion, which doesn't match the requested WinUI major version $WinUIMajorVersion."
    }

    $WinUIMajorVersion = $impliedVersion
    $selected = @($UIFramework)
}
else {
    if ($null -eq $WinUIMajorVersion) {
        $nonUwpTargets = @($requested | Where-Object { $_ -notin @('uwp', 'netstandard') })
        $WinUIMajorVersion = if ($requested -contains 'uwp' -and $nonUwpTargets.Count -eq 0) { 2 } else { 3 }
    }

    $selected = @($frameworks.Keys | Where-Object { $frameworks[$_].WinUI -eq $WinUIMajorVersion })
}

$primary = @($selected | ForEach-Object { $frameworks[$_].Targets })
$allowed = $primary

if (@($selected | Where-Object { $_ -in $withNetstandard }).Count -gt 0) {
    $allowed += 'netstandard'
}

$resolved = @($requested | Where-Object { $_ -in $allowed })

if ($requested.Count -gt 0 -and @($resolved | Where-Object { $_ -in $primary }).Count -eq 0) {
    throw "None of the requested MultiTargets ($requested) are supported with WinUI $WinUIMajorVersion ($($selected -join ', ')). Use WinUI 2 for 'uwp', WinUI 3 for 'wasdk' and all Uno MultiTargets, and WinUI 0 for 'netstandard'."
}

$uiFrameworks = @()
foreach ($name in $frameworks.Keys) {
    if ($name -ne 'none' -and @($frameworks[$name].Targets | Where-Object { $_ -in $resolved }).Count -gt 0) {
        $uiFrameworks += $name
    }
}

return [PSCustomObject]@{
    MultiTargets      = [string[]]$resolved
    WinUIMajorVersion = [int]$WinUIMajorVersion
    UIFrameworks      = [string[]]$uiFrameworks
}
