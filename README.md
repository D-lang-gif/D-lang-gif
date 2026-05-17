# D-lang-gif / RMV Capital Workspace

Repositorio de trabajo para organizar el flujo **RMV Capital** con una estructura modular, auditable y segura.

> **Aviso importante:** el flujo incluido trabaja en modo simulación. Genera registros locales de auditoría, pero no transfiere fondos reales, no autoriza pagos y no contacta bancos.

## Qué se agregó

- Un lanzador Windows: `rmv-capital/TransferirCapitalRMV_Launcher.bat`.
- Un script principal PowerShell: `rmv-capital/TransferirCapitalRMV_Core.ps1`.
- Un módulo reutilizable: `rmv-capital/modules/RMVCapital/RMVCapital.psm1`.
- Configuración editable: `rmv-capital/config/rmv-capital.config.json`.
- Documentación operativa: `docs/OPERACION_RMV.md`.

## Inicio rápido

1. Cree el archivo `rmv-capital/LICENSE.RMV` con el valor esperado por `authString`.
2. Ajuste `rmv-capital/config/rmv-capital.config.json` según su entorno.
3. En Windows, ejecute `rmv-capital/TransferirCapitalRMV_Launcher.bat`.
4. Revise los registros generados en `rmv-capital/ledger/`.

## Objetivo del módulo

El módulo separa la lógica en funciones claras para:

- Validar licencia local.
- Crear directorios y archivos de persistencia.
- Verificar un nodo local opcional.
- Generar firma/hash de auditoría.
- Escribir registros JSONL en persistencia triple.

Consulte [docs/OPERACION_RMV.md](docs/OPERACION_RMV.md) para más detalles.
