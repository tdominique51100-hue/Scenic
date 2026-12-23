#!/bin/sh
# Teste Lire-mon-PC.ps1 avec un Windows simulé. Nécessite pwsh et lua5.1.
set -e
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cp -r optmiserFPS "$tmp/"
check() { # nom, données PowerShell, vérification Lua
  pwsh -NoProfile -Command "
    [Threading.Thread]::CurrentThread.CurrentCulture = 'fr-FR'
    function global:Get-CimInstance { param(\$ClassName) $2 }
    & '$tmp/optmiserFPS/Windows/Lire-mon-PC.ps1'" > "$tmp/log" || { cat "$tmp/log"; exit 1; }
  lua5.1 -e "local ns = {} assert(loadfile('$tmp/optmiserFPS/Materiel.lua'))('x', ns) local p = ns.PC assert($3)"
  echo "ok     $1"
}
check "deux barrettes, nom avec caractères spéciaux" "
  switch (\$ClassName) {
    Win32_Processor { [pscustomobject]@{ Name = 'AMD \"Ryzen\" 7\\ 7800X3D  ]] (R) '; NumberOfCores = 8; NumberOfLogicalProcessors = 16 } }
    Win32_PhysicalMemory { 1..2 | % { [pscustomobject]@{ Capacity = [uint64]16GB; Speed = 6000; ConfiguredClockSpeed = 4800 } } }
  }" "p.cpu == 'AMD Ryzen 7 7800X3D (R)' and p.cores == 8 and p.threads == 16 and p.ramGB == 32 and p.ramModules == 2 and p.ramRated == 6000 and p.ramActual == 4800"
check "barrettes non communiquées" "
  switch (\$ClassName) {
    Win32_Processor { [pscustomobject]@{ Name = 'Intel'; NumberOfCores = 4; NumberOfLogicalProcessors = 8 } }
    Win32_ComputerSystem { [pscustomobject]@{ TotalPhysicalMemory = [uint64]16.9e9 } }
  }" "p.ramGB == 16 and p.ramModules == 0 and p.ramRated == 0"
before=$(cat "$tmp/optmiserFPS/Materiel.lua")
if pwsh -NoProfile -Command "function global:Get-CimInstance { throw 'WMI en panne' }; & '$tmp/optmiserFPS/Windows/Lire-mon-PC.ps1'; exit \$LASTEXITCODE" >/dev/null; then echo "ECHEC  panne non signalée"; exit 1; fi
[ "$before" = "$(cat "$tmp/optmiserFPS/Materiel.lua")" ] && echo "ok     panne : signalée, fichier intact"
