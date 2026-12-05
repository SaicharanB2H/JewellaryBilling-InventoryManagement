param([string]$InputDocx, [string]$OutputDir)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$projectWord = New-Object -ComObject Word.Application
$projectWord.Visible = $false
$projectWord.DisplayAlerts = 0
try {
    $projectDoc = $projectWord.Documents.Open($InputDocx, $false, $false)
    for ($pass=0; $pass -lt 3; $pass++) {
        $projectDoc.Repaginate()
        $projectDoc.Fields.Update() | Out-Null
        foreach ($toc in $projectDoc.TablesOfContents) { $toc.Update() }
        foreach ($section in $projectDoc.Sections) {
            foreach ($footer in $section.Footers) { $footer.Range.Fields.Update() | Out-Null }
        }
    }
    $projectDoc.Repaginate()
    $projectDoc.Save()
    $projectDoc.ExportAsFixedFormat((Join-Path $OutputDir 'report.pdf'),17)
    Write-Output ('Pages: ' + $projectDoc.ComputeStatistics(2))
    $projectDoc.Close(0)
} finally { $projectWord.Quit() }
