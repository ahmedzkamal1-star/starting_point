$libPath = Join-Path $PSScriptRoot "lib"
$count = 0

Get-ChildItem -Path $libPath -Recurse -Include "*.dart" | ForEach-Object {
    $file = $_.FullName
    $text = [System.IO.File]::ReadAllText($file, [System.Text.Encoding]::UTF8)
    
    if ($text.Contains("'../../../core/")) {
        $newText = $text.Replace("'../../../core/", "'package:one_pixel/core/")
        [System.IO.File]::WriteAllText($file, $newText, [System.Text.Encoding]::UTF8)
        $count++
        Write-Host "Fixed: $($_.Name)"
    }
}

Write-Host ""
Write-Host "Done! Fixed $count files."
