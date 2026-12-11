# =========================================================================
#  Installerar Kursappen (Docker-kursen) som ett vanligt program med ikon
#  i Start-menyn och på skrivbordet.
#
#  Du behöver inte köra den här filen direkt. Dubbelklicka i stället på:
#    installera.cmd      installerar Kursappen (eller installerar om)
#    avinstallera.cmd    tar bort Kursappen
#
#  Kursappen körs med Python direkt från repomappen, så när läraren
#  uppdaterar den (git pull) startar den om av sig själv. Python behöver
#  inte vara installerat: kursens egen Python hämtas till
#  %LOCALAPPDATA%\KursappenDocker\python första gången.
# =========================================================================
param([switch]$Avinstallera)

# Continue: felen från docker och python kontrolleras med $LASTEXITCODE i stället
$ErrorActionPreference = 'Continue'
$repo = Split-Path $PSScriptRoot -Parent
$app = Join-Path $repo 'verktyg\kursappen\app.py'
$namn = 'Kursappen Docker'
$genvagar = @(
    (Join-Path ([Environment]::GetFolderPath('Programs')) "$namn.lnk"),
    (Join-Path ([Environment]::GetFolderPath('Desktop')) "$namn.lnk")
)
# Startar med Windows (utan att öppna webbläsaren), så att arbetet pushas av sig själv
$autostart = Join-Path ([Environment]::GetFolderPath('Startup')) "$namn.lnk"

function Stoppa-App {
    try {
        Invoke-RestMethod -Method Post -Uri 'http://127.0.0.1:5283/api/stang' -TimeoutSec 3 | Out-Null
        Write-Host "Stänger $namn som är igång ..."
        Start-Sleep -Seconds 1
    } catch {
        # inte igång
    }
}

Write-Host ""
if ($Avinstallera) {
    Stoppa-App
    ($genvagar + $autostart) | Where-Object { Test-Path $_ } | Remove-Item
    $pyMapp = Join-Path $env:LOCALAPPDATA 'KursappenDocker\python'
    $anvandarPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ($anvandarPath) {
        [Environment]::SetEnvironmentVariable('Path', (($anvandarPath -split ';') | Where-Object { $_ -and $_ -ne $pyMapp }) -join ';', 'User')
    }
    if (Test-Path $pyMapp) { Remove-Item $pyMapp -Recurse -Force }
    Write-Host "$namn är avinstallerad. Dina filer och commits påverkas inte." -ForegroundColor Green
    exit 0
}

# 1. Kursens egen Python. Hämtas en gång till din profil: ingen installation och inga administratörsrättigheter.
#    Alla elever får samma version, oavsett vad som redan finns på datorn.
$pyVersion = '3.13.1'
$pyMapp = Join-Path $env:LOCALAPPDATA 'KursappenDocker\python'
$python = Join-Path $pyMapp 'python.exe'
if (-not (Test-Path $python)) {
    $arkitektur = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'amd64' }
    $url = "https://www.python.org/ftp/python/$pyVersion/python-$pyVersion-embed-$arkitektur.zip"
    $zip = Join-Path $env:TEMP "python-$pyVersion-embed.zip"
    Write-Host "Hämtar Python $pyVersion (ungefär 10 MB, görs en gång) ..."
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing -ErrorAction Stop
        if (Test-Path $pyMapp) { Remove-Item $pyMapp -Recurse -Force }
        New-Item -ItemType Directory -Force -Path $pyMapp | Out-Null
        Expand-Archive $zip -DestinationPath $pyMapp -Force -ErrorAction Stop
        Remove-Item $zip -Force
    } catch {
        Write-Host "Kunde inte hämta Python från python.org: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "Är datorn ansluten till internet? Stoppar skolans nät python.org, be läraren om hjälp."
        exit 1
    }
}
& $python -c "import http.server, json, socket, subprocess, webbrowser; print('Python fungerar')"
if ($LASTEXITCODE -ne 0) {
    Write-Host "Python startade inte. Ta bort mappen $pyMapp och kör installera.cmd igen." -ForegroundColor Red
    exit 1
}
$pythonw = Join-Path $pyMapp 'pythonw.exe'
Write-Host "Python: $python"

# Så att du kan skriva "python" i nya PowerShell-fönster (övning 17-19), om ingen annan Python finns.
# Läggs först i din egen PATH (inte datorns), före Microsoft Store-genvägen som bara öppnar Store.
$annanPython = Get-Command python.exe -All -ErrorAction SilentlyContinue |
    Where-Object { $_.Source -notlike '*\WindowsApps\*' -and $_.Source -ne $python }
if (-not $annanPython) {
    $anvandarPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $anvandarPath) { $anvandarPath = '' }
    if (($anvandarPath -split ';') -notcontains $pyMapp) {
        [Environment]::SetEnvironmentVariable('Path', ($pyMapp + ';' + $anvandarPath).TrimEnd(';'), 'User')
        Write-Host "Kommandot python finns nu i nya PowerShell-fönster."
    }
}

# 2. Är Docker igång?
docker version --format '{{.Server.Version}}' *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Docker svarar inte. Starta Docker Desktop, vänta tills det är igång och kör installera.cmd igen." -ForegroundColor Red
    exit 1
}

# 3. Bygg miljön som kontrollerna körs i (görs en gång, tar en stund)
Stoppa-App
& $python $app --bygg
if ($LASTEXITCODE -ne 0) {
    Write-Host "Kunde inte bygga kontrollerna. Läs felet ovanför och fråga läraren." -ForegroundColor Red
    exit 1
}

# 4. Genvägar i Start-menyn och på skrivbordet (utan svart fönster)
$skal = New-Object -ComObject WScript.Shell
foreach ($fil in $genvagar) {
    New-Item -ItemType Directory -Force -Path (Split-Path $fil) | Out-Null
    $genvag = $skal.CreateShortcut($fil)
    $genvag.TargetPath = $pythonw
    $genvag.Arguments = "`"$app`""
    $genvag.WorkingDirectory = $repo
    $genvag.Description = 'Kursappen: din progression i Docker-kursen'
    $genvag.Save()
}
$genvag = $skal.CreateShortcut($autostart)
$genvag.TargetPath = $pythonw
$genvag.Arguments = "`"$app`" --inte-oppna"
$genvag.WorkingDirectory = $repo
$genvag.Description = 'Kursappen startar med Windows och pushar ditt arbete av sig själv'
$genvag.Save()

Write-Host ""
Write-Host "Klart! $namn finns nu i Start-menyn och på skrivbordet, och startar med Windows." -ForegroundColor Green
Write-Host "Den sparar och pushar ditt arbete av sig själv, så att läraren ser din progression."
Write-Host "Startar $namn ..."
Start-Process -FilePath $pythonw -ArgumentList "`"$app`"" -WorkingDirectory $repo
