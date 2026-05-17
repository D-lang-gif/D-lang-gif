[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path -Path $PSScriptRoot -ChildPath 'config/rmv-capital.config.json')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$rootPath = (Resolve-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath '..')).Path
$modulePath = Join-Path -Path $PSScriptRoot -ChildPath 'modules/RMVCapital/RMVCapital.psm1'

Import-Module $modulePath -Force

Write-Host "`n=== RMV CAPITAL: ORGANIZADOR DE SOBERANÍA ===`n" -ForegroundColor Cyan
Write-Host '[AVISO] Modo seguro/simulación: genera auditoría local, no transfiere fondos reales.' -ForegroundColor Yellow
Write-Host '[FASE 1] Verificación de licencia, estructura y nodo local...' -ForegroundColor Yellow

try {
    $result = Invoke-RMVCapitalTransfer -ConfigPath $ConfigPath -RootPath $rootPath

    Write-Host "  ✅ Licencia validada en: $($result.License.Path)" -ForegroundColor Green
    Write-Host "  ✅ Nodo local: $($result.LocalNode.Status)" -ForegroundColor Green
    Write-Host "`n[FASE 2] Registro local de operación generado..." -ForegroundColor Yellow
    Write-Host "  TransferID: $($result.Record.transferId)" -ForegroundColor Green
    Write-Host "  Firma: $($result.Record.signature)" -ForegroundColor Green
    Write-Host "  Método de firma: $($result.Record.signatureMethod)" -ForegroundColor Green
    Write-Host "  Estado: $($result.Record.status)" -ForegroundColor Green

    Write-Host "`n[FASE 3] Persistencia triple..." -ForegroundColor Yellow
    foreach ($write in $result.Writes) {
        if ($write.Success) {
            Write-Host "  ✅ $($write.Path)" -ForegroundColor Green
        }
        else {
            Write-Host "  ❌ $($write.Path): $($write.Message)" -ForegroundColor Red
        }
    }

    Write-Host "`n=== OPERACIÓN LOCAL COMPLETA ===" -ForegroundColor Green
    Write-Host 'Revise los archivos JSONL de ledger para auditoría y conciliación interna.' -ForegroundColor Yellow
}
catch {
    Write-Host "  ❌ ERROR: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host '  Cree o corrija LICENSE.RMV antes de ejecutar de nuevo.' -ForegroundColor Yellow
    exit 1
}
