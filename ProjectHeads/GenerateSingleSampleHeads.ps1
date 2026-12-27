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
    
    [Parameter(HelpMessage = "The path to the containing folder for a component where sample heads should be generated.")] 
    [string]$componentPath,

    [Parameter(HelpMessage = "Print the contents of the generated solution file.")]
    [switch]$UseDiagnostics = $false,

    [switch]$IncludeReferencedProjects = $true,

    [bool]$Launch = $true
)

# Use & and a separate script path variable to avoid issues with parameter passing
$scriptPath = "$PSScriptRoot/../GenerateSingleSolution.ps1"
& $scriptPath -MultiTargets $MultiTargets -ExcludeMultiTargets $ExcludeMultiTargets -WinUIMajorVersion $WinUIMajorVersion -UseDiagnostics:$UseDiagnostics -IncludeReferencedProjects:$IncludeReferencedProjects -Launch $Launch -componentPath $componentPath