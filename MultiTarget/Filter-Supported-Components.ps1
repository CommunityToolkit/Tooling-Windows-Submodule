<#
.SYNOPSIS
    Given a list of components, filters them based on their support for the specified MultiTarget TFM(s) and WinUI major version.

.DESCRIPTION
    This script checks each component to determine if it supports the specified MultiTarget TFM(s) and WinUI major version.
    It returns a list of components that are supported for the given parameters.

.PARAMETER MultiTargets
    Specifies the MultiTarget TFM(s) to include for building the components.

.PARAMETER WinUIMajorVersion
    Specifies the WinUI major version to use. WinUI 2 is only supported by 'uwp', WinUI 3 by 'wasdk' and all Uno targets, and WinUI 0 indicates non-WinUI components (e.g. netstandard). Can be omitted if -UIFramework is specified.

.PARAMETER UIFramework
    Specifies the UI framework to filter the components for: 'uwp' (WinUI 2), 'winui' (WinUI 3, Windows App SDK), 'uno' (all Uno targets, WinUI 3) or 'none' (non-WinUI). The requested MultiTargets are narrowed to the ones of that framework, and the WinUI major version is implied.

.NOTES
    Author: Arlo Godfrey
    Date:   6/6/2025
#>
Param (
    [ValidateSet('all', 'wasm', 'uwp', 'wasdk', 'wpf', 'linuxgtk', 'macos', 'ios', 'android', 'netstandard')]
    [Alias("mt")]
    [Parameter(Mandatory=$true)]
    [string[]]$MultiTargets,

    [Alias("c")]
    [Parameter(Mandatory=$true)]
    [string[]]$Components,

    [Alias("winui")]
    [Nullable[int]]$WinUIMajorVersion = $null,

    [ValidateSet('none', 'uwp', 'winui', 'uno')]
    [Alias("ui")]
    [string]$UIFramework
)

if ($MultiTargets -eq 'all') {
    $MultiTargets = @('wasm', 'uwp', 'wasdk', 'wpf', 'linuxgtk', 'macos', 'ios', 'android', 'netstandard')
}

if ($UIFramework) {
    $resolved = & $PSScriptRoot\Resolve-MultiTargets.ps1 -MultiTargets $MultiTargets -WinUIMajorVersion $WinUIMajorVersion -UIFramework $UIFramework
    $MultiTargets = $resolved.MultiTargets
    $WinUIMajorVersion = $resolved.WinUIMajorVersion
}
elseif ($null -eq $WinUIMajorVersion) {
    throw "Specify either -WinUIMajorVersion or -UIFramework."
}

$supportedComponents = @();

if ($Components -eq @('all')) {
    $Components = @('**')
}

foreach ($ComponentName in $Components) {
    # Find all components source csproj (when wildcard), or find specific component csproj by name.
    $path = "$PSScriptRoot/../../components/$ComponentName/src/*.csproj"
    
    foreach ($componentCsproj in Get-ChildItem -Path $path) {
        # Get component name from csproj path
        $componentPath = Get-Item "$componentCsproj/../../"
        $componentName = $($componentPath.BaseName);

        # Get supported MultiTarget for this component
        $supportedMultiTargets = & $PSScriptRoot\Get-MultiTargets.ps1 -component $componentName
        
        $componentSupportResult = & $PSScriptRoot\Test-Component-Support.ps1 `
            -RequestedMultiTargets $MultiTargets `
            -SupportedMultiTargets $supportedMultiTargets `
            -Component $componentName `
            -WinUIMajorVersion $WinUIMajorVersion

        if ($componentSupportResult.IsSupported -eq $true) {
            $supportedComponents += $componentName
        }
    }
}


return $supportedComponents;