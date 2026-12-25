# Installe un serveur Cobblemon 1.8.4 (Minecraft 1.21.1, Fabric) dans ce dossier.
# Ne touche a rien d'autre sur le PC. Peut etre relance sans perdre le monde.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$racine  = Split-Path -Parent $PSScriptRoot
$serveur = Join-Path $racine 'serveur'
$mods    = Join-Path $serveur 'mods'
$java    = Join-Path $racine 'java'

function Get-Fichier($Nom, $Url, $Dest, $Algo, $Hash) {
    if ($Hash -and (Test-Path -LiteralPath $Dest) -and
        (Get-FileHash -LiteralPath $Dest -Algorithm $Algo).Hash -eq $Hash) {
        Write-Host "  [OK] $Nom (déjà là)" -ForegroundColor Green
        return
    }
    Write-Host "  Téléchargement : $Nom ..."
    $tmp = "$Dest.part"
    $wc = New-Object System.Net.WebClient
    $wc.Headers.Add('User-Agent', 'serveur-cobblemon-installer')
    try { $wc.DownloadFile($Url, $tmp) }
    catch {
        # Secours : l'outil curl fourni avec Windows
        Write-Host "  Nouvel essai avec curl ($($_.Exception.Message))"
        & curl.exe -fsSL --retry 3 -o $tmp $Url
        if ($LASTEXITCODE -ne 0) { throw "Impossible de télécharger $Nom (code curl $LASTEXITCODE)." }
    } finally { $wc.Dispose() }
    if ($Hash -and (Get-FileHash -LiteralPath $tmp -Algorithm $Algo).Hash -ne $Hash) {
        Remove-Item -LiteralPath $tmp
        throw "Le fichier $Nom reçu est abîmé ou différent de l'original. Relance l'installation."
    }
    Move-Item -LiteralPath $tmp -Destination $Dest -Force
    Write-Host "  [OK] $Nom" -ForegroundColor Green
}

try { Start-Transcript -Path (Join-Path $racine 'installation.log') -Force | Out-Null } catch {}

try {
    Write-Host "`n=== Installation du serveur Cobblemon ===`n" -ForegroundColor Cyan
    [void][IO.Directory]::CreateDirectory($mods)

    # --- Licence Minecraft : c'est à toi de l'accepter ---
    $eula = Join-Path $serveur 'eula.txt'
    if (-not (Test-Path -LiteralPath $eula)) {
        Write-Host "Pour héberger un serveur, il faut accepter la licence de Minecraft :"
        Write-Host "https://aka.ms/MinecraftEULA" -ForegroundColor Yellow
        $rep = Read-Host "Tape OUI si tu l'acceptes"
        if ($rep.Trim() -ne 'oui') { throw "Licence non acceptée : installation annulée." }
        [IO.File]::WriteAllText($eula, "eula=true`r`n")
    }

    Write-Host "`n1/3  Java 21"
    if (Test-Path -LiteralPath (Join-Path $java 'bin/java.exe')) {
        Write-Host "  [OK] Java (déjà là)" -ForegroundColor Green
    } else {
        $zip = Join-Path $racine 'java.zip'
        $ext = Join-Path $racine 'java-tmp'
        Get-Fichier 'Java 21 (Eclipse Temurin)' 'https://github.com/adoptium/temurin21-binaries/releases/download/jdk-21.0.13.1%2B2/OpenJDK21U-jre_x64_windows_hotspot_21.0.13.1_2.zip' $zip 'SHA256' 'e15ee1e54a5a3b38027a09cedfa87bc3348d7dd3ce50866dd3d9671d7fffc6c1'
        if (Test-Path -LiteralPath $ext) { Remove-Item -LiteralPath $ext -Recurse -Force }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $ext)
        $dossier = @(Get-ChildItem -LiteralPath $ext -Directory)[0].FullName
        if (Test-Path -LiteralPath $java) { Remove-Item -LiteralPath $java -Recurse -Force }
        Move-Item -LiteralPath $dossier -Destination $java
        Remove-Item -LiteralPath $ext -Recurse -Force
        Remove-Item -LiteralPath $zip
    }

    Write-Host "`n2/3  Serveur Fabric (Minecraft 1.21.1)"
    $jar = Join-Path $serveur 'fabric-server.jar'
    if (Test-Path -LiteralPath $jar) { Write-Host "  [OK] Fabric (déjà là)" -ForegroundColor Green }
    else { Get-Fichier 'Fabric' 'https://meta.fabricmc.net/v2/versions/loader/1.21.1/0.20.1/2.0.1/server/jar' $jar }

    Write-Host "`n3/3  Mods"
    Get-Fichier 'Cobblemon 1.8.4' 'https://cdn.modrinth.com/data/MdwFAVRL/versions/PdOzYHKU/Cobblemon-fabric-1.8.4%2B1.21.1.jar' `
        (Join-Path $mods 'Cobblemon-fabric-1.8.4+1.21.1.jar') 'SHA512' `
        '8ba3bc7eb0bb6d52309ca339dfc9fb11adcffebe36d183e0a8df7c8e741edbcbc436c60cc877fd2b42aa224670825cf4f55946676b58ecf0e998f9feae2173c2'
    Get-Fichier 'Fabric API' 'https://cdn.modrinth.com/data/P7dR8mSH/versions/xAFIszFy/fabric-api-0.116.19%2B1.21.1.jar' `
        (Join-Path $mods 'fabric-api-0.116.19+1.21.1.jar') 'SHA512' `
        'f63299c1af20f56938b34cfdd800dceb867906cd02c4c9ff05181c5f2bf4b4511febe4e0ff47541ed22684db560974b4de93952c11cc5ea77165a7c614f26b82'

    # --- Réglages (jamais écrasés s'ils existent déjà) ---
    $props = Join-Path $serveur 'server.properties'
    if (-not (Test-Path -LiteralPath $props)) {
        [IO.File]::WriteAllText($props, (@(
            'motd=Serveur Cobblemon', 'server-port=25565', 'max-players=10', 'online-mode=true',
            'white-list=true', 'enforce-whitelist=true', 'difficulty=normal',
            'allow-flight=true', 'view-distance=8', 'simulation-distance=6') -join "`r`n") + "`r`n")
    }
    $fram = Join-Path $serveur 'ram.txt'
    if (-not (Test-Path -LiteralPath $fram)) {
        $go = 16
        try { $go = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB) } catch {}
        $ram = if ($go -ge 30) { 8 } elseif ($go -ge 14) { 6 } else { 4 }
        [IO.File]::WriteAllText($fram, "$ram`r`n")
        Write-Host "`nRAM du PC : $go Go. RAM donnée au serveur : $ram Go (modifiable dans serveur\ram.txt)."
        if ($go -lt 14) { Write-Host "Attention : c'est juste pour jouer et héberger sur le même PC." -ForegroundColor Yellow }
    }

    Write-Host "`nInstallation terminée. Double-clique sur 2-LANCER-LE-SERVEUR.bat" -ForegroundColor Green
} catch {
    Write-Host "`nERREUR (ligne $($_.InvocationInfo.ScriptLineNumber)) : $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Vérifie ta connexion, puis relance 1-INSTALLER.bat. Si ça recommence, envoie-moi ce message."
    try { Stop-Transcript | Out-Null } catch {}
    exit 1
}
try { Stop-Transcript | Out-Null } catch {}
