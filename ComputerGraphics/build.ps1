$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$cmakeCommand = Get-Command cmake.exe -ErrorAction SilentlyContinue
if ($cmakeCommand) {
    $cmake = $cmakeCommand.Source
} else {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (!(Test-Path $vswhere)) { throw 'Install Visual Studio 2022 with Desktop development with C++ and CMake tools.' }
    $cmake = & $vswhere -latest -products '*' -version '[17.0,18.0)' -find 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe' | Select-Object -First 1
    if (!$cmake -or !(Test-Path $cmake)) { throw 'CMake not found. Install C++ CMake tools for Windows.' }
}
& $cmake -S . -B build -G 'Visual Studio 17 2022' -A x64
if ($LASTEXITCODE -ne 0) { throw 'CMake configuration failed.' }
& $cmake --build build --config Release --parallel
if ($LASTEXITCODE -ne 0) { throw 'Compilation failed.' }
foreach ($name in 'Tutorial01','Tutorial02','Tutorial04','Tutorial06','Tutorial07') {
    $dir = Join-Path $PSScriptRoot "build\bin\Release\$name"
    if (!(Test-Path (Join-Path $dir "$name.exe"))) { throw "Missing executable: $name" }
    $fx = Join-Path $PSScriptRoot "$name\$name.fx"
    if (Test-Path $fx) { Copy-Item $fx $dir -Force }
    if ($name -eq 'Tutorial07') { Copy-Item "$PSScriptRoot\Tutorial07\seafloor.dds" $dir -Force }
}
Write-Host 'Build complete. Run .\run.ps1 1 or .\capture.ps1.'
