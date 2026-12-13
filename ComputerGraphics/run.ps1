param(
    [Parameter(Mandatory=$true, Position=0)][ValidateRange(1,5)][int]$Lab,
    [Parameter(Position=1)][double]$Frame
)
$ErrorActionPreference = 'Stop'
$names = @('Tutorial01','Tutorial02','Tutorial04','Tutorial06','Tutorial07')
$name = $names[$Lab - 1]
$dir = Join-Path $PSScriptRoot "build\bin\Release\$name"
$exe = Join-Path $dir "$name.exe"
if (!(Test-Path $exe)) { throw 'Run build.ps1 first.' }
if ($PSBoundParameters.ContainsKey('Frame')) {
    if ($Lab -lt 3) { throw 'Fixed frames are available for labs 3-5.' }
    $t = $Frame.ToString([Globalization.CultureInfo]::InvariantCulture)
    Start-Process -FilePath $exe -WorkingDirectory $dir -ArgumentList "--frame $t"
} else {
    Start-Process -FilePath $exe -WorkingDirectory $dir
}
