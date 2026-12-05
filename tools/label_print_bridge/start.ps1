param([switch]$PreviewOnly, [switch]$Stop, [switch]$Pair)
$studioPath = 'C:\Users\saich\Downloads\LabelPrintStudio-v2.2.1-win64\LabelPrintStudio'
$pythonPath = Join-Path $studioPath 'python\python.exe'
if (!(Test-Path -LiteralPath $pythonPath)) { throw 'Update studioPath in start.ps1 to your LabelPrint Studio folder.' }
$bridgeArgs = @((Join-Path $PSScriptRoot 'bridge.py'), '--studio', $studioPath)
if ($PreviewOnly) { $bridgeArgs += '--dry-run' }
if ($Stop) { $bridgeArgs += '--stop' }
if ($Pair) { $bridgeArgs += '--pairing' }
& $pythonPath @bridgeArgs
