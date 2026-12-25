@echo off
title Serveur Cobblemon
set "MOI=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:MOI,[Text.Encoding]::UTF8); & ([scriptblock]::Create(($t -split '(?m)^#PS#\r?$',2)[1]))"
if errorlevel 1 pause
exit /b
#PS#
# Installe le jeu dans un dossier a part (AppData\Local\ServeurCobblemon), puis lance la partie.
# Ne demande aucun droit administrateur et ne touche pas a ton Minecraft habituel.
# Ta connexion Microsoft se fait dans Prism Launcher : ce script ne voit jamais ton mot de passe.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$config    = 'https://raw.githubusercontent.com/wurglor/serveur-cobblemon/main/serveur.json'
$prismUrl  = 'https://github.com/PrismLauncher/PrismLauncher/releases/download/12.0.0/PrismLauncher-Windows-MinGW-w64-Portable-12.0.0.zip'
$prismHash = '5bbcca31731ec5e267e8492899f51f983b4ee2ba79e220d1ba467c651073e593'

$base  = Join-Path $env:LOCALAPPDATA 'ServeurCobblemon'
$prism = Join-Path $base 'prism'
$inst  = Join-Path $prism 'instances/cobblemon'
$jeu   = Join-Path $inst '.minecraft'
$exe   = Join-Path $prism 'prismlauncher.exe'

function New-Dossier($d) { [void][IO.Directory]::CreateDirectory($d) }
function Write-Texte($f, $t) { New-Dossier (Split-Path -Parent $f); [IO.File]::WriteAllText($f, $t) }
function Test-Hash($f, $algo, $h) {
    (Test-Path -LiteralPath $f) -and (Get-FileHash -LiteralPath $f -Algorithm $algo).Hash -eq $h
}
function Get-Fichier($url, $dest, $algo, $hash) {
    if (Test-Hash $dest $algo $hash) { return }
    New-Dossier (Split-Path -Parent $dest)
    $tmp = "$dest.part"
    for ($i = 1; $i -le 3; $i++) {
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'wurglor/serveur-cobblemon')
        try {
            $wc.DownloadFile($url, $tmp)
            if (Test-Hash $tmp $algo $hash) { Move-Item -LiteralPath $tmp -Destination $dest -Force; return }
            $err = 'fichier incomplet ou modifié'
        } catch { $err = $_.Exception.Message } finally { $wc.Dispose() }
        Start-Sleep -Seconds (2 * $i)
    }
    throw "Téléchargement impossible : $(Split-Path -Leaf $dest) ($err)"
}
# Refuse tout chemin qui sortirait du dossier du jeu
function Get-Cible($rel) {
    $racine = [IO.Path]::GetFullPath($jeu) + [IO.Path]::DirectorySeparatorChar
    $c = [IO.Path]::GetFullPath((Join-Path $jeu $rel))
    if (-not $c.StartsWith($racine)) { throw "Chemin refusé dans le modpack : $rel" }
    $c
}
function Write-ListeServeurs($nom, $adresse) {
    $ms = New-Object IO.MemoryStream
    $txt = { param($s) $b = [Text.Encoding]::UTF8.GetBytes($s); $ms.WriteByte($b.Length -shr 8); $ms.WriteByte($b.Length -band 255); $ms.Write($b, 0, $b.Length) }
    $ms.WriteByte(10); & $txt ''
    $ms.WriteByte(9); & $txt 'servers'; $ms.WriteByte(10); 0, 0, 0, 1 | ForEach-Object { $ms.WriteByte($_) }
    $ms.WriteByte(8); & $txt 'ip'; & $txt $adresse
    $ms.WriteByte(8); & $txt 'name'; & $txt $nom
    $ms.WriteByte(0); $ms.WriteByte(0)
    [IO.File]::WriteAllBytes((Join-Path $jeu 'servers.dat'), $ms.ToArray())
}

try {
    Write-Host "`n  Serveur Cobblemon`n" -ForegroundColor Green
    New-Dossier $base

    # Adresse et modpack : relus à chaque lancement, avec la dernière copie en secours
    $copie = Join-Path $base 'serveur.json'
    try {
        $wc = New-Object System.Net.WebClient
        $wc.Encoding = [Text.Encoding]::UTF8
        $txt = $wc.DownloadString($config)
        $cfg = $txt | ConvertFrom-Json
        Write-Texte $copie $txt
    } catch {
        if (-not (Test-Path -LiteralPath $copie)) { throw "Pas de connexion au site du serveur. Vérifie ton accès à Internet." }
        $cfg = [IO.File]::ReadAllText($copie) | ConvertFrom-Json
    }
    $adresse = "$($cfg.adresse)".Trim()
    if ($adresse -and $adresse -notmatch '^[A-Za-z0-9][A-Za-z0-9.\-]*(:\d{1,5})?$') { throw "L'adresse du serveur est mal écrite dans serveur.json." }

    # 1. Le lanceur
    if (-not (Test-Path -LiteralPath $exe)) {
        Write-Host '  1/3  Lanceur du jeu...'
        $zip = Join-Path $base 'prism.zip'
        Get-Fichier $prismUrl $zip 'SHA256' $prismHash
        New-Dossier $prism
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            # L'exécutable est écrit en dernier : sa présence prouve que tout est extrait
            foreach ($e in @($z.Entries | Where-Object Name | Sort-Object { $_.FullName -eq 'prismlauncher.exe' })) {
                $c = Join-Path $prism $e.FullName
                New-Dossier (Split-Path -Parent $c)
                [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $c, $true)
            }
        } finally { $z.Dispose() }
        Remove-Item -LiteralPath $zip
    } else { Write-Host '  1/3  Lanceur déjà installé' }

    # Réglages posés d'avance, pour que la connexion Microsoft soit la seule question
    $pcfg = Join-Path $prism 'prismlauncher.cfg'
    if (-not (Test-Path -LiteralPath $pcfg)) {
        Write-Texte $pcfg "[General]`nConfigVersion=1.3`nLanguage=fr`nApplicationTheme=dark`nIconTheme=pe_colored`nAutomaticJavaDownload=true`nAutomaticJavaSwitch=true`nUserAskedAboutAutomaticJavaDownload=true`n"
    }

    # 2. Le modpack
    $marque = Join-Path $inst 'modpack-installe.txt'
    $pack = $cfg.modpack
    $avant = if (Test-Path -LiteralPath $marque) { [IO.File]::ReadAllText($marque).Trim() } else { '' }
    if ($avant -ne $pack.sha512) {
        if ($pack.url -notlike 'https://cdn.modrinth.com/*') { throw 'Adresse de modpack refusée.' }
        Write-Host "  2/3  Cobblemon $($pack.version)..."
        $mr = Join-Path $base 'modpack.mrpack'
        Get-Fichier $pack.url $mr 'SHA512' $pack.sha512
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead($mr)
        try {
            $sr = New-Object IO.StreamReader($z.GetEntry('modrinth.index.json').Open(), [Text.Encoding]::UTF8)
            $index = $sr.ReadToEnd() | ConvertFrom-Json
            $sr.Dispose()
            $liste = @($index.files | Where-Object { -not $_.env -or $_.env.client -eq 'required' })
            $gardes = @{}
            $n = 0
            foreach ($f in $liste) {
                $n++
                Write-Host ("`r       Fichier {0} sur {1}   " -f $n, $liste.Count) -NoNewline
                $u = @($f.downloads)[0]
                if ($u -notlike 'https://cdn.modrinth.com/*') { throw "Source refusée : $u" }
                $c = Get-Cible $f.path
                $gardes[$c] = $true
                Get-Fichier $u $c 'SHA512' $f.hashes.sha512
            }
            Write-Host ''
            foreach ($prefixe in 'overrides/', 'client-overrides/') {
                foreach ($e in $z.Entries) {
                    if (-not $e.Name -or -not $e.FullName.StartsWith($prefixe)) { continue }
                    $rel = $e.FullName.Substring($prefixe.Length)
                    $c = Get-Cible $rel
                    $gardes[$c] = $true
                    # Lors d'une mise à jour, les réglages du joueur restent en place
                    if ($avant -and (Test-Path -LiteralPath $c) -and -not $rel.StartsWith('mods/')) { continue }
                    New-Dossier (Split-Path -Parent $c)
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $c, $true)
                }
            }
        } finally { $z.Dispose() }
        # Retire les mods d'une ancienne version du pack
        $mods = Join-Path $jeu 'mods'
        if ($avant -and (Test-Path -LiteralPath $mods)) {
            $noms = @($gardes.Keys | ForEach-Object { Split-Path -Leaf $_ })
            Get-ChildItem -LiteralPath $mods -Filter *.jar | Where-Object { $noms -notcontains $_.Name } | Remove-Item
        }
        $mc = $index.dependencies.minecraft
        $fl = $index.dependencies.'fabric-loader'
        Write-Texte (Join-Path $inst 'mmc-pack.json') ('{"formatVersion":1,"components":[{"uid":"net.minecraft","version":"' + $mc + '","important":true},{"uid":"net.fabricmc.fabric-loader","version":"' + $fl + '"}]}')
        $icfg = Join-Path $inst 'instance.cfg'
        if (-not (Test-Path -LiteralPath $icfg)) {
            $go = 16
            try { $go = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB) } catch {}
            $mo = if ($go -ge 14) { 4096 } else { 3072 }
            Write-Texte $icfg "[General]`nConfigVersion=1.3`nInstanceType=OneSix`nname=Serveur Cobblemon`niconKey=default`nOverrideMemory=true`nMinMemAlloc=1024`nMaxMemAlloc=$mo`n"
        }
        Write-Texte $marque $pack.sha512
        Remove-Item -LiteralPath $mr
    } else { Write-Host "  2/3  Cobblemon $($pack.version) déjà installé" }

    # Serveur visible dans le menu Multijoueur
    $vu = Join-Path $inst 'adresse.txt'
    $ancienne = if (Test-Path -LiteralPath $vu) { [IO.File]::ReadAllText($vu) } else { '' }
    if ($adresse -and $adresse -ne $ancienne) { Write-ListeServeurs $cfg.nom $adresse; Write-Texte $vu $adresse }

    # Raccourci sur le Bureau
    try {
        $moi = Join-Path $base 'Jouer.bat'
        if ($env:MOI -ne $moi) { Copy-Item -LiteralPath $env:MOI -Destination $moi -Force }
        $lien = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Jouer sur le serveur Cobblemon.lnk'
        if (-not (Test-Path -LiteralPath $lien)) {
            $s = (New-Object -ComObject WScript.Shell).CreateShortcut($lien)
            $s.TargetPath = $moi
            $s.WorkingDirectory = $base
            $s.IconLocation = "$exe,0"
            $s.Save()
        }
    } catch {}

    # 3. En jeu
    Write-Host '  3/3  Lancement du jeu' -ForegroundColor Green
    if (-not (Test-Path -LiteralPath (Join-Path $prism 'accounts.json'))) {
        Write-Host "`n  Une fenêtre va s'ouvrir : clique sur le bouton Microsoft et connecte-toi." -ForegroundColor Yellow
        Write-Host "  Le jeu démarre ensuite tout seul. La première fois, compte quelques minutes."
    }
    $arguments = @('--launch', 'cobblemon')
    if ($adresse) { $arguments += '--server', $adresse }
    else { Write-Host "`n  L'adresse du serveur n'est pas encore publiée : le jeu s'ouvre sur le menu." -ForegroundColor Yellow }
    Start-Process -FilePath $exe -ArgumentList $arguments -WorkingDirectory $prism
    Start-Sleep -Seconds 8
    exit 0
} catch {
    Write-Host "`n`n  Ça n'a pas marché : $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  Relance Jouer.bat : l'installation reprend où elle s'est arrêtée.`n"
    exit 1
}
