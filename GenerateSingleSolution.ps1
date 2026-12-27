<#
.SYNOPSIS
    Uses the dotnet template tool to copy and rename project heads to run sample code for different platforms.

.DESCRIPTION
    This is used to centralize configuration and reduce duplication of copying these heads for every project.
    This script also generates a solution (.slnx) for the project and will open it in Visual Studio.

.PARAMETER componentPath
    Folder for the project to copy the project heads to.

.PARAMETER MultiTargets
    Specifies the MultiTarget TFM(s) to include for building the components. The default value is 'uwp', 'wasm', 'wasdk'.

.PARAMETER ExcludeMultiTargets
    Specifies the MultiTarget TFM(s) to exclude for building the components. The default value excludes targets that require additional tooling or workloads to build. Run uno-check to install the required workloads.

.PARAMETER Component
    The name of the components to generate project and solution references for. Defaults to an empty string.

.PARAMETER WinUIMajorVersion
    Specifies the WinUI major version to use. WinUI 2 is only supported by 'uwp', while WinUI 3 is supported by 'wasdk' and all Uno targets. If not specified, WinUI 2 is used when only 'uwp' is requested, otherwise WinUI 3.

.PARAMETER UseDiagnostics
    Print the contents of the generated solution file.

.PARAMETER IncludeReferencedProjects
    Also add the projects referenced by the component's projects (such as other components) to the solution, which Visual Studio needs to restore it.
    Enabled by default. Every project has to be evaluated with MSBuild for this, pass -IncludeReferencedProjects:$false to skip it.

.PARAMETER Launch
    Specifies whether to open the solution after generation (Windows only). Default is $true.

.EXAMPLE
    C:\PS> .\GenerateSingleSampleHeads -componentPath components\testproj
    Builds project heads for component in testproj directory.

.NOTES
    Author: Windows Community Toolkit Labs Team
    Date:   Feb 9, 2023
#>
Param (
    [ValidateSet('all', 'wasm', 'uwp', 'wasdk', 'wpf', 'linuxgtk', 'macos', 'ios', 'android')]
    [Alias("mt")]
    [string[]]$MultiTargets = @('uwp', 'wasm', 'wasdk'),

    [string[]]$ExcludeMultiTargets = @(),

    [Alias("winui")]
    [Nullable[int]]$WinUIMajorVersion = $null,

    [Alias("c")]
    [string]$Component,
    
    [Parameter(HelpMessage = "The path to the containing folder for a component where sample heads should be generated.")] 
    [string]$componentPath,

    [Parameter(HelpMessage = "Print the contents of the generated solution file.")]
    [switch]$UseDiagnostics = $false,

    [switch]$IncludeReferencedProjects = $true,

    [bool]$Launch = $true
)

if ($null -ne $Env:Path -and $Env:Path.ToLower().Contains("msbuild") -eq $false) {
    Write-Host
    Write-Host -ForegroundColor Red "Please run from a command window that has MSBuild.exe on the PATH"
    Write-Host
    Write-Host "Press any key to continue"
    [void]$host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")

    Exit
}

# If Component (name) is provided, use a known path to find componentPath
if ($null -ne $Component -and $Component -ne '')
{
    $componentPath = Get-Item "$PSScriptRoot/../components/$Component/"
}

# If componentPath is not provided or is an empty string, use the current directory $pwd
if ($null -eq $componentPath -or $componentPath -eq '')
{
    $componentPath = $pwd
}

# Remove trailing slash
$componentPath = $componentPath.TrimEnd('\').TrimEnd('/')

# Component check
# -----------------

# Check that the component path exists
if (-not (Test-Path $componentPath -PathType Container))
{
    Write-Error "Component path '$componentPath' does not exist."
    Exit
}

# Check that the path contains a src folder
if (-not (Test-Path "$componentPath/src" -PathType Container))
{
    Write-Error "Provided path '$componentPath' does not contain a 'src' folder and may not be a component."
    Exit
}

# Multitarget handling
# -----------------

if ($MultiTargets.Contains('all')) {
    $MultiTargets = @('wasm', 'uwp', 'wasdk', 'wpf', 'linuxgtk', 'macos', 'ios', 'android')
}

if ($null -eq $ExcludeMultiTargets)
{
    $ExcludeMultiTargets = @()
}

# WinUI 2 is only supported by uwp, and WinUI 3 by wasdk and Uno. Both uwp and wasdk share a targetframework, so they cannot be enabled at once.
$resolved = & $PSScriptRoot/MultiTarget/Resolve-MultiTargets.ps1 -MultiTargets $MultiTargets -ExcludeMultiTargets $ExcludeMultiTargets -WinUIMajorVersion $WinUIMajorVersion
$MultiTargets = $resolved.MultiTargets

# Generate required props for preferences
& $PSScriptRoot/MultiTarget/UseTargetFrameworks.ps1 -MultiTargets $MultiTargets

# Head generation
# -----------------

$headsFolderName = "heads"
$componentName = (Get-Item $componentPath -ErrorAction Stop).Name

$outputHeadsDir = "$componentPath\$headsFolderName";

# Remove existing heads directory to refresh
Write-Output "Removing existing heads directory: $outputHeadsDir"
Remove-Item -Recurse -Force $outputHeadsDir -ErrorAction SilentlyContinue;

# Intall our heads as a temporary template
Write-Output "Installing SingleComponent template"
dotnet new --install "$PSScriptRoot/ProjectHeads/SingleComponent" --force

# We need to copy files from the target directory path
Push-Location $componentPath

# Copy and rename projects
# Set output folder to 'heads' instead of default
Write-Output "Generating heads for $componentName in $outputHeadsDir"
dotnet new ct-tooling-heads -n $componentName -o $headsFolderName

# Remove template, as just for script
Write-Output "Uninstalling SingleComponent template"
dotnet new --uninstall "$PSScriptRoot/ProjectHeads/SingleComponent"

# go back to main working directory
Pop-Location

# Generate Solution
# ------------------

$componentFullPath = (Get-Item $componentPath).FullName
$generatedSolutionFilePath = Join-Path $componentFullPath "$componentName.slnx"

Write-Output "Generating solution for $componentName in $generatedSolutionFilePath"

# Include all projects in the component folder (src, samples, tests)
$projects = @(
    Get-ChildItem -LiteralPath $componentFullPath -Directory |
        ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File -Filter '*.*proj' }
)

# The component and the heads target Windows (and need a specific platform) if UWP or WinAppSdk is used
$usesWindows = $MultiTargets -contains 'uwp' -or $MultiTargets -contains 'wasdk'
$platformSpecificProjects = @()
if ($usesWindows) {
    $platformSpecificProjects += $projects | Where-Object { $_.Directory.Name -in @('src', 'samples') }
}

# All heads are included by default since they reside in the same folder as the component.
# Remove any heads that are not required for the solution.
# TODO: this handles separate project heads, but won't directly handle the unified Skia head from Uno.
# Once we have that, just do a transform on the csproj filename inside this loop to decide the same csproj for those separate MultiTargets.
$heads = @()
foreach ($multitarget in $MultiTargets) {
    # capitalize first letter, avoid case sensitivity issues on linux
    $csprojFileNamePartForMultiTarget = $multitarget.substring(0,1).ToUpper() + $multitarget.Substring(1).ToLower()

    $foundHeads = @(Get-ChildItem -LiteralPath $outputHeadsDir -Directory | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File -Filter "*$csprojFileNamePartForMultiTarget.csproj" })

    if ($foundHeads.Count -eq 0) {
        Write-Warning "No project head could be found in $outputHeadsDir for MultiTarget $multitarget. Skipping."
        continue
    }

    $heads += $foundHeads

    if ($multitarget -in @('uwp', 'wasdk')) {
        $platformSpecificProjects += $foundHeads
    }
}

$projects += $heads

# Include common dependencies required for solution to build
$projects += Get-ChildItem -LiteralPath "$PSScriptRoot/CommunityToolkit.App.Shared" -File -Filter '*.shproj'
$projects += Get-ChildItem -LiteralPath "$PSScriptRoot/CommunityToolkit.Tests.Shared" -File -Filter '*.shproj'
$projects += Get-ChildItem -LiteralPath "$PSScriptRoot/CommunityToolkit.Tooling.SampleGen" -File -Filter '*.csproj'
$projects += Get-ChildItem -LiteralPath "$PSScriptRoot/CommunityToolkit.Tooling.TestGen" -File -Filter '*.csproj'
$projects += Get-ChildItem -LiteralPath "$PSScriptRoot/CommunityToolkit.Tooling.XamlNamedPropertyRelay" -File -Filter '*.csproj'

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
