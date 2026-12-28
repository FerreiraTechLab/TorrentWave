# Instala o TorrentWave em silêncio, confere que ele abre, que um segundo link
# usa a mesma instância e que a desinstalação não deixa restos. Usado no CI.
$ErrorActionPreference = 'Stop'
$shots = Join-Path $PWD 'build\capturas'
New-Item -ItemType Directory -Force $shots | Out-Null

function Save-Screenshot($name) {
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing
        $area = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $image = New-Object System.Drawing.Bitmap $area.Width, $area.Height
        $graphics = [System.Drawing.Graphics]::FromImage($image)
        $graphics.CopyFromScreen($area.Left, $area.Top, 0, 0, $image.Size)
        $image.Save((Join-Path $shots "$name.png"))
    } catch {
        Write-Warning "Sem captura de tela: $_"
    }
}

function Assert($condition, $message) {
    if (-not $condition) {
        Save-Screenshot 'falha'
        throw $message
    }
    Write-Host "ok: $message"
}

function Get-App { @(Get-Process torrentwave -ErrorAction SilentlyContinue) }

$setup = Get-Item dist\*-setup.exe
$install = Start-Process $setup '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
Assert ($install.ExitCode -eq 0) 'instalador termina sem erro'
$uninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
$entry = Get-ItemProperty $uninstallKey | Where-Object DisplayName -like 'TorrentWave*'
Assert $entry 'aparece em Aplicativos instalados'
$exe = Join-Path $entry.InstallLocation 'torrentwave.exe'
foreach ($file in 'torrentwave.exe', 'torrent-rasterbar.dll', 'vcruntime140.dll', 'msvcp140.dll') {
    Assert (Test-Path (Join-Path $entry.InstallLocation $file)) "$file foi instalado"
}

$hash = 'e75a1a6b922815d64cfa9b8904208d3a85143495'
# Pelo protocolo registrado, como faz o navegador.
Start-Process "magnet:?xt=urn:btih:$hash&dn=Primeiro+link"
Start-Sleep 12
Save-Screenshot '01-link-com-app-fechado'
$app = Get-App
Assert ($app.Count -eq 1) 'o link magnet abre o app'
Assert ($app[0].MainWindowTitle -eq 'TorrentWave') 'a janela aparece'

$second = Start-Process $exe "`"magnet:?xt=urn:btih:$hash&dn=Segundo+link`"" -PassThru
Assert ($second.WaitForExit(10000)) 'a segunda instância termina sozinha'
Start-Sleep 3
Save-Screenshot '02-link-com-app-aberto'
Assert ((Get-App).Count -eq 1) 'continua uma instância só'

$app[0].CloseMainWindow() | Out-Null
Assert ($app[0].WaitForExit(15000)) 'fecha pela janela'

$uninstaller = Join-Path $entry.InstallLocation 'unins000.exe'
Start-Process $uninstaller '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait
Start-Sleep 3
Assert (-not (Test-Path $exe)) 'a desinstalação remove o app'
Assert (-not (Test-Path 'HKCU:\Software\Classes\magnet')) 'a desinstalação libera os links magnet'
