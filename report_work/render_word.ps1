param([string]$InputDocx, [string]$OutputDir)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$reportWord = New-Object -ComObject Word.Application
$reportWord.Visible = $false
$reportWord.DisplayAlerts = 0
try {
    $reportDoc = $reportWord.Documents.Open($InputDocx, $false, $true)
    $reportDoc.Repaginate()
    $reportDoc.Fields.Update() | Out-Null
    $reportDoc.Repaginate()
    $reportDoc.Fields.Update() | Out-Null
    $reportResults = @()
    foreach ($reportField in $reportDoc.Fields) {
        $reportResults += @{ code = $reportField.Code.Text; result = $reportField.Result.Text }
    }
    $reportResults | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $OutputDir 'fields.json') -Encoding utf8
    $reportDoc.ExportAsFixedFormat((Join-Path $OutputDir 'report.pdf'), 17)
    Write-Output ('Pages: ' + $reportDoc.ComputeStatistics(2))
    $reportDoc.Close(0)
} finally { $reportWord.Quit() }
