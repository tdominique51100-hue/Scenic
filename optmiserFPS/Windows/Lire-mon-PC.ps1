# optmiserFPS : lit le processeur et la RAM, puis les écrit dans Materiel.lua pour l'addon.
# Aucun droit administrateur, aucun accès à Internet, aucun autre fichier modifié.
param([string]$Destination = (Join-Path (Split-Path -Parent $PSScriptRoot) 'Materiel.lua'))

$ErrorActionPreference = 'Stop'

function ConvertTo-LuaText([string]$Text) {
    # Seuls des caractères sans risque dans une chaîne Lua sont gardés.
    $clean = $Text -replace '[^A-Za-z0-9 ()@.,+/_-]', ''
    return '"' + ($clean -replace '\s+', ' ').Trim() + '"'
}

try {
    $folder = Split-Path -Parent $Destination
    if (-not (Test-Path (Join-Path $folder 'optmiserFPS.toc'))) {
        throw "Ce script doit rester dans le dossier Windows de l'addon optmiserFPS."
    }

    $cpus = @(Get-CimInstance -ClassName Win32_Processor)
    $modules = @(Get-CimInstance -ClassName Win32_PhysicalMemory | Where-Object { $_.Capacity })
    $cores = [int]($cpus | Measure-Object -Property NumberOfCores -Sum).Sum
    $threads = [int]($cpus | Measure-Object -Property NumberOfLogicalProcessors -Sum).Sum

    # La somme des barrettes est exacte ; Windows, lui, retire la part réservée au matériel.
    $bytes = ($modules | Measure-Object -Property Capacity -Sum).Sum
    if (-not $bytes) { $bytes = (Get-CimInstance -ClassName Win32_ComputerSystem).TotalPhysicalMemory }
    $ramGB = [int][math]::Round($bytes / 1GB)

    # La barrette la plus lente fixe la vitesse de l'ensemble. 0 = non communiquée.
    $rated = [int]($modules | Where-Object { $_.Speed } | Measure-Object -Property Speed -Minimum).Minimum
    $actual = [int]($modules | Where-Object { $_.ConfiguredClockSpeed } |
        Measure-Object -Property ConfiguredClockSpeed -Minimum).Minimum

    $lines = @(
        '-- Rempli par Windows\Lire-mon-PC.bat. Relance le script si le PC change.'
        'local _, ns = ...'
        'ns.PC = {'
        "  cpu = $(ConvertTo-LuaText $cpus[0].Name),"
        "  cores = $cores,"
        "  threads = $threads,"
        "  ramGB = $ramGB,"
        "  ramModules = $($modules.Count),"
        "  ramRated = $rated,"
        "  ramActual = $actual,"
        "  date = `"$((Get-Date).ToString('dd/MM/yyyy', [Globalization.CultureInfo]::InvariantCulture))`","
        '}'
    )
    [IO.File]::WriteAllText($Destination, ($lines -join "`r`n") + "`r`n", (New-Object Text.UTF8Encoding $false))

    Write-Host ''
    Write-Host "Processeur : $($cpus[0].Name.Trim()) ($cores coeurs, $threads threads)"
    Write-Host "RAM        : $ramGB Go, $($modules.Count) barrette(s), $actual MT/s"
    Write-Host ''
    Write-Host 'C''est enregistré. Dans WoW, tape /reload (ou lance le jeu).' -ForegroundColor Green
} catch {
    Write-Host ''
    Write-Host "Échec : $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Si l''accès est refusé, vérifie que tu peux modifier le dossier de l''addon.'
    exit 1
}
