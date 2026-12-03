<#
.SYNOPSIS
    Generates the solution file comprising of platform heads for samples, individual component projects, and tests.

.DESCRIPTION
    Used mostly for CI building of everything and testing end-to-end scenarios involving the full
    sample app experience.

    Otherwise it is recommended to focus on an individual component's solution instead.

.PARAMETER MultiTargets
    Specifies the MultiTarget TFM(s) to include for building the components. The default value is 'all'.

.PARAMETER ExcludeMultiTargets
    Specifies the MultiTarget TFM(s) to exclude for building the components. The default value excludes targets that require additional tooling or workloads to build. Run uno-check to install the required workloads.

.PARAMETER Components
    The names of the components to generate project and solution references for. Defaults to all components.

.PARAMETER ExcludeComponents
    The names of the components to exclude when generating solution and project references. Defaults to none.

.PARAMETER WinUIMajorVersion
  Specifies the WinUI major version to use when building an Uno head. Also decides the package id and dependency variant. The default value is '2'.

.PARAMETER UseDiagnostics
    Print the contents of the generated solution file.

.PARAMETER IncludeReferencedProjects
    Also add the projects referenced by the included projects to the solution. This is slow, as every project has to be evaluated with MSBuild.

.PARAMETER Launch
    Specifies whether to open the solution after generation (Windows only). Default is $true.

.EXAMPLE
    C:\PS> .\GenerateAllSolution -MultiTargets wasdk
    Build a solution that doesn't contain UWP projects.

.NOTES
    Author: Windows Community Toolkit Labs Team
    Date:   April 27, 2022
#>
Param (
    [ValidateSet('all', 'wasm', 'uwp', 'wasdk', 'wpf', 'linuxgtk', 'macos', 'ios', 'android', 'netstandard')]
    [Alias("mt")]
    [string[]]$MultiTargets = @('uwp', 'wasm', 'wasdk'),

    [ValidateSet('wasm', 'uwp', 'wasdk', 'wpf', 'linuxgtk', 'macos', 'ios', 'android', 'netstandard')]
    [string[]]$ExcludeMultiTargets = @(), # default settings

    [Alias("c")]
    [string[]]$Components = @('all'),

    [Alias("winui")]
    [int]$WinUIMajorVersion = 3,

    [string[]]$ExcludeComponents,

    [switch]$UseDiagnostics = $false,

    [switch]$IncludeReferencedProjects = $false,

    [bool]$Launch = $true
)

if ($MultiTargets.Contains('all')) {
    $MultiTargets = @('wasm', 'uwp', 'wasdk', 'wpf', 'linuxgtk', 'macos', 'ios', 'android', 'netstandard')
}

if ($null -eq $ExcludeMultiTargets)
{
    $ExcludeMultiTargets = @()
}

# Both uwp and wasdk share a targetframework. Both cannot be enabled at once.
# If both are supplied, remove one based on WinUIMajorVersion.
if ($MultiTargets.Contains('uwp') -and $MultiTargets.Contains('wasdk'))
{
    if ($WinUIMajorVersion -eq 2)
    {
        $ExcludeMultiTargets = $ExcludeMultiTargets + 'wasdk'
    }
    else
    {
        $ExcludeMultiTargets = $ExcludeMultiTargets + 'uwp'
    }
}

$MultiTargets = $MultiTargets | Where-Object { $_ -notin $ExcludeMultiTargets }

# Generate required props for "All" solution preferences.
& ./tooling/MultiTarget/GenerateAllProjectReferences.ps1 -MultiTargets $MultiTargets -Components $Components -ExcludeComponents $ExcludeComponents
& ./tooling/MultiTarget/UseTargetFrameworks.ps1 -MultiTargets $MultiTargets

# Use the specified MultiTarget TFM and WinUI version
# WinUI 0 indicates non-WinUI projects (e.g. netstandard) should be built.
if ($WinUIMajorVersion -ne 0) {
    & $PSScriptRoot\MultiTarget\UseUnoWinUI.ps1 $WinUIMajorVersion
}
# Set up constant values
$generatedSolutionFilePath = Join-Path $PSScriptRoot '../CommunityToolkit.AllComponents.slnx'

# Projects to include
$projects = @()
$platformSpecificProjects = @()

# Common/Dependencies for shared infrastructure
$projects += Get-ChildItem -Path "$PSScriptRoot/CommunityToolkit*" -Directory |
    ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File -Filter '*.*proj' }

# Individual projects
if ($Components -eq @('all')) {
    $Components = @('**')
}

$allUsedMultiTargetPrefs = @()

foreach ($componentName in $Components) {
    if ($ExcludeComponents -contains $componentName) {
        continue;
    }
    
    foreach ($componentPath in Get-Item "$PSScriptRoot/../components/$componentName/") {
        $multiTargetPrefs = & $PSScriptRoot\MultiTarget\Get-MultiTargets.ps1 -component $($componentPath.BaseName)

        $usedMultiTargetPrefs = $multiTargetPrefs.Where({ $MultiTargets.Contains($_) });
        $shouldReferenceInSolution = $usedMultiTargetPrefs.Count -gt 0
        
        if ($shouldReferenceInSolution) {
            Write-Output "Add component $componentPath to solution";
            $allUsedMultiTargetPrefs += $usedMultiTargetPrefs
            
            $componentProjects = @()
            $componentProjects += Get-ChildItem -LiteralPath "$componentPath/src" -File -Filter '*.csproj' -ErrorAction SilentlyContinue
            $componentProjects += Get-ChildItem -LiteralPath "$componentPath/samples" -File -Filter '*.Samples.csproj' -ErrorAction SilentlyContinue
            $projects += $componentProjects
            $projects += Get-ChildItem -LiteralPath "$componentPath/tests" -File -Filter '*.shproj' -ErrorAction SilentlyContinue

            # Components using UWP or WinAppSdk need a specific platform
            if ($usedMultiTargetPrefs -contains 'uwp' -or $usedMultiTargetPrefs -contains 'wasdk') {
                $platformSpecificProjects += $componentProjects
            }
        } else {
            Write-Warning "Component $($componentPath.BaseName) doesn't MultiTarget any of $MultiTargets and won't be added to the solution.";
        }
    }
}

# Deployable sample gallery heads
# Only include heads for requested MultiTargets if components were included that use them.
# ===
# TODO: this handles separate project heads, but won't directly handle the unified Skia head from Uno.
# Once we have that, just do a transform on the csproj filename inside this loop to decide the same csproj for those separate MultiTargets.
# ===
$heads = @()

foreach ($multitarget in ($allUsedMultiTargetPrefs | Select-Object -Unique)) {
    # capitalize first letter, avoid case sensitivity issues on linux
    $csprojFileNamePartForMultiTarget = $multitarget.substring(0,1).ToUpper() + $multitarget.Substring(1).ToLower()

    $foundHeads = @(Get-ChildItem -Path "$PSScriptRoot/ProjectHeads/AllComponents" -Recurse -File -Filter "*.$csprojFileNamePartForMultiTarget.csproj")

    if ($foundHeads.Count -eq 0) {
        Write-Warning "No project head could be found for MultiTarget $multitarget. Skipping."
        continue
    }

    $heads += $foundHeads

    if ($multitarget -in @('uwp', 'wasdk')) {
        $platformSpecificProjects += $foundHeads
    }
}

$projects += $heads

# The sample app heads are the ones to deploy, not the test heads
$deployableProjects = $heads | Where-Object { $_.Name -notlike '*.Tests.*' }

& $PSScriptRoot/GenerateSolutionFile.ps1 `
    -OutputPath $generatedSolutionFilePath `
    -Projects $projects.FullName `
    -PlatformSpecificProjects $platformSpecificProjects.FullName `
    -DeployableProjects $deployableProjects.FullName `
    -IncludeReferencedProjects:$IncludeReferencedProjects `
    -Launch:$Launch `
    -UseDiagnostics:$UseDiagnostics
