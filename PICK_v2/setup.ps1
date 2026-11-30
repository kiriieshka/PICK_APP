$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
function Invoke-Flutter {
    & flutter @args
    if ($LASTEXITCODE -ne 0) { throw "Flutter exited with code $LASTEXITCODE" }
}
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Flutter SDK not found in PATH.' }
if (!(Test-Path android) -or !(Test-Path ios)) {
    $temp = Join-Path ([System.IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString())
    try {
        New-Item -ItemType Directory -Path $temp | Out-Null
        $project = Join-Path $temp 'pick_app'
        Invoke-Flutter create --no-pub "--platforms=android,ios" --org com.picktraining --project-name pick_app $project
        foreach ($platform in @('android','ios')) {
            if (!(Test-Path $platform)) { Copy-Item (Join-Path $project $platform) $platform -Recurse }
        }
        if (!(Test-Path '.metadata')) { Copy-Item (Join-Path $project '.metadata') '.metadata' }
    } finally { Remove-Item $temp -Recurse -Force }
}
& python tools/configure_native.py
if ($LASTEXITCODE -ne 0) { throw "Native configuration failed" }
Invoke-Flutter pub get
Invoke-Flutter analyze --no-fatal-infos --no-fatal-warnings
Invoke-Flutter test
Write-Host 'Ready: flutter run'
