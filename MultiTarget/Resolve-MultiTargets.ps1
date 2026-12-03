<#
.SYNOPSIS
    Resolves which MultiTargets can be enabled together for a given WinUI major version.

.DESCRIPTION
    WinUI 2 is only supported by the native 'uwp' MultiTarget (and by 'netstandard', which doesn't use WinUI).
    WinUI 3 is supported by 'wasdk' and by all the Uno MultiTargets ('wasm', 'wpf', 'linuxgtk', 'macos', 'ios', 'android').
    The 'uwp' and 'wasdk' MultiTargets share the same TargetFrameworks, so they can never be enabled at once.

    WinUI 0 indicates non-WinUI projects (e.g. netstandard) should be built, and the MultiTargets are left unchanged.

.PARAMETER MultiTargets
    The MultiTargets that were requested. 'all' must have already been expanded.

.PARAMETER ExcludeMultiTargets
    The MultiTargets to exclude.

.PARAMETER WinUIMajorVersion
    The WinUI major version to use. If not specified, WinUI 2 is used when only 'uwp' (and optionally 'netstandard') is requested, otherwise WinUI 3.

.OUTPUTS
    An object with the resolved 'MultiTargets' and the effective 'WinUIMajorVersion'.
#>
Param (
    [Parameter(Mandatory = $true)]
    [string[]]$MultiTargets,

    [string[]]$ExcludeMultiTargets = @(),

    [Nullable[int]]$WinUIMajorVersion = $null
)

if ($null -ne $WinUIMajorVersion -and $WinUIMajorVersion -notin @(0, 2, 3)) {
    throw "WinUI major version $WinUIMajorVersion is not supported. Use 2 (uwp), 3 (wasdk and Uno), or 0 (non-WinUI)."
}

$requested = @($MultiTargets | Where-Object { $_ -notin $ExcludeMultiTargets })

if ($null -eq $WinUIMajorVersion) {
    $nonUwpTargets = @($requested | Where-Object { $_ -notin @('uwp', 'netstandard') })
    $WinUIMajorVersion = if ($requested -contains 'uwp' -and $nonUwpTargets.Count -eq 0) { 2 } else { 3 }
}

$resolved = @(switch ($WinUIMajorVersion) {
    2 { @($requested | Where-Object { $_ -in @('uwp', 'netstandard') }) }
    3 { @($requested | Where-Object { $_ -ne 'uwp' }) }
    default { $requested }
})

if ($requested.Count -gt 0) {
    if ($WinUIMajorVersion -eq 2 -and $resolved -notcontains 'uwp') {
        throw "WinUI 2 is only supported by the 'uwp' MultiTarget, which was not requested (requested: $requested)."
    }

    if ($resolved.Count -eq 0) {
        throw "None of the requested MultiTargets ($requested) are supported with WinUI $WinUIMajorVersion. Use WinUI 2 for 'uwp', and WinUI 3 for 'wasdk' and all Uno MultiTargets."
    }
}

return [PSCustomObject]@{
    MultiTargets      = [string[]]$resolved
    WinUIMajorVersion = [int]$WinUIMajorVersion
}
