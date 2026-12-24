# Starts all of Project 3 on Windows: Jenkins, the full run in WSL, then every page in the browser.
param([double]$MinFreeGB = 4)   # free space needed on C: (one run can use about 2.5 GB)
$free = [math]::Round((Get-PSDrive C).Free / 1GB, 1)
if ($free -lt $MinFreeGB) {
    Write-Host "Only $free GB free on C:. Free at least $MinFreeGB GB, or restart the PC, then run this again." -ForegroundColor Red
    exit 1
}
Write-Host "C: has $free GB free."

function Start-Jenkins {
    if (Get-NetTCPConnection -LocalPort 8080 -State Listen -ErrorAction SilentlyContinue) { return }
    Write-Host "Starting Jenkins in the background (log: $env:TEMP\jenkins-p3.log)..."
    $p = Start-Process java -ArgumentList '-Xmx512m', '-jar', 'C:\Jenkins\jenkins.war', '--httpPort=8080' -WindowStyle Hidden -PassThru `
        -RedirectStandardError "$env:TEMP\jenkins-p3.log" -RedirectStandardOutput "$env:TEMP\jenkins-p3.out"
    Write-Host "To stop Jenkins later: Stop-Process -Id $($p.Id)"
}
Start-Jenkins

wsl -d Ubuntu -- bash -c "cd ~/mlops-project-3 && scripts/ci.sh all"
if ($LASTEXITCODE -ne 0) {
    Write-Host "A step failed. Read the last lines above." -ForegroundColor Red
    exit 1
}

Start-Jenkins   # only if it has stopped in the meantime

# Opens each page as soon as it answers, while the next command keeps the pages running
$opener = Start-Job {
    $pages = @(
        @('Kubeflow', 'http://localhost:8089', 'http://localhost:8089'),
        @('MLflow', 'http://localhost:5003', 'http://localhost:5003/#/models/IrisProject3Model'),
        @('Model', 'http://localhost:8088/ping', 'http://localhost:8088/ping'),
        @('Jenkins', 'http://localhost:8080/login', 'http://localhost:8080/job/mlops-project3/')
    )
    foreach ($p in $pages) {
        $ok = $false
        for ($i = 0; $i -lt 40 -and -not $ok; $i++) {
            try { $ok = (Invoke-WebRequest $p[1] -UseBasicParsing -TimeoutSec 5).StatusCode -eq 200 } catch { Start-Sleep 2 }
        }
        if ($ok) { Start-Process $p[2]; "$($p[0]) opened" } else { "$($p[0]) did not answer at $($p[1])" }
    }
}
Write-Host "Jenkins:     http://localhost:8080  (log in, open mlops-project3, click Build Now)"
wsl -d Ubuntu -- bash -c "cd ~/mlops-project-3 && scripts/ci.sh open_pages"
Receive-Job $opener -Wait
