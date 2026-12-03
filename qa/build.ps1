param(
    [Parameter(Mandatory)][string]$Godot,
    [string]$TemplateDirectory,
    [string]$OutputDirectory
)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$python = Get-Command py -ErrorAction SilentlyContinue
if (!$python) { $python = Get-Command python -ErrorAction SilentlyContinue }
if (!$python) { throw 'Install Python 3 to validate localization coverage before export.' }
& $python.Source -B -X utf8 (Join-Path $PSScriptRoot 'check_localization.py')
if ($LASTEXITCODE -ne 0) { throw 'Localization validation failed.' }
$release = if ($OutputDirectory) {
    if ([IO.Path]::IsPathRooted($OutputDirectory)) { [IO.Path]::GetFullPath($OutputDirectory) } else { [IO.Path]::GetFullPath((Join-Path $project $OutputDirectory)) }
} else { Join-Path $project 'release' }
$previousAppData = $env:APPDATA
$buildId = [guid]::NewGuid().ToString('N')
$staging = Join-Path $project ('.scratch/build-' + $buildId)
$windowsExe = Join-Path $staging 'SwitchyardExpress.exe'
$webDirectory = Join-Path $staging 'web'
try {
    New-Item -ItemType Directory -Force -Path $webDirectory | Out-Null
    if ($TemplateDirectory) {
        $portableHome = Join-Path $staging 'appdata'
        $templateHome = Join-Path $portableHome 'Godot/export_templates/4.7.stable.mono'
        $standardHome = Join-Path $portableHome 'Godot/export_templates/4.7.stable'
        New-Item -ItemType Directory -Force -Path $templateHome,$standardHome | Out-Null
        foreach ($name in @('windows_release_x86_64.exe','web_nothreads_release.zip')) {
            $input = Join-Path $TemplateDirectory $name
            if (!(Test-Path -LiteralPath $input)) { throw "Missing matching Godot export template: $input" }
            Copy-Item -LiteralPath $input -Destination (Join-Path $templateHome $name)
            New-Item -ItemType HardLink -Path (Join-Path $standardHome $name) -Target (Join-Path $templateHome $name) -Force | Out-Null
        }
        $env:APPDATA = $portableHome
    }
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        $diagnostics = & $Godot --headless --path $project --import 2>&1
        $importExit = $LASTEXITCODE
        $problems = @($diagnostics | Where-Object { "$_" -match 'SCRIPT ERROR|(^|\s)ERROR:' })
        if ($importExit -eq 0 -and $problems.Count -eq 0) { break }
        # A Windows access violation can interrupt the first import while leaving valid cached assets.
        if ($importExit -eq -1073741819 -and $problems.Count -eq 0 -and $attempt -lt 3) {
            Write-Warning "Godot import attempt $attempt ended with a Windows access violation. Retrying with the files already imported."
            continue
        }
        $report = if ($problems.Count -gt 0) { $problems } else { $diagnostics | Select-Object -Last 25 }
        throw "Godot import failed (exit $importExit).$([Environment]::NewLine)$($report -join [Environment]::NewLine)"
    }
    foreach ($pair in @(@('Windows',$windowsExe),@('Web',(Join-Path $webDirectory 'index.html')))) {
        $destination = $pair[1]
        $records = & $Godot --headless --path $project --export-release $pair[0] $destination 2>&1
        $failed = $LASTEXITCODE -ne 0
        $errorsFound = @($records | Where-Object { "$_" -match 'SCRIPT ERROR|(^|\s)ERROR:' })
        if ($failed -or $errorsFound.Count -gt 0 -or !(Test-Path -LiteralPath $destination)) {
            throw "$($pair[0]) export failed.$([Environment]::NewLine)$($records -join [Environment]::NewLine)"
        }
        Get-Item -LiteralPath $destination | Select-Object FullName,Length
    }
    & $python.Source -B -X utf8 (Join-Path $PSScriptRoot 'package_store.py') --directory $release --windows-exe $windowsExe --web-directory $webDirectory
    if ($LASTEXITCODE -ne 0) { throw 'Release packaging failed.' }
} finally {
    $env:APPDATA = $previousAppData
    if (Test-Path -LiteralPath $staging) {
        $resolved = (Resolve-Path -LiteralPath $staging).Path
        $expected = [IO.Path]::GetFullPath((Join-Path $project ('.scratch/build-' + $buildId)))
        if ($resolved -eq $expected -and !(Get-Item -LiteralPath (Split-Path $resolved),$resolved | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint })) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
