# RMV Capital: estructura segura de operación local

Este repositorio organiza el flujo **RMV Capital** como un módulo auditable y seguro. La implementación crea registros JSONL locales para pruebas, conciliación y trazabilidad interna; **no transfiere fondos reales, no autoriza pagos y no se integra con bancos**.

## Estructura creada

```text
rmv-capital/
├── TransferirCapitalRMV_Launcher.bat
├── TransferirCapitalRMV_Core.ps1
├── config/
│   └── rmv-capital.config.json
└── modules/
    └── RMVCapital/
        └── RMVCapital.psm1
```

## Uso en Windows

1. Cree `rmv-capital/LICENSE.RMV` con el contenido exacto configurado en `authString`.
2. Revise `rmv-capital/config/rmv-capital.config.json` y ajuste rutas, monto o destino si corresponde.
3. Ejecute `rmv-capital/TransferirCapitalRMV_Launcher.bat`.
4. Revise los archivos JSONL creados en `rmv-capital/ledger/`.

## Principios de seguridad

- El modo predeterminado es `simulation`.
- Cada ejecución produce un `transferId`, `payloadHash`, `signature` y `status` auditables.
- La firma usa el nodo local si está disponible; si no, usa SHA-256 directo sobre el payload.
- Los ledgers son JSON Lines para soportar registros incrementales y verificables.

## Personalización

La configuración principal está en `rmv-capital/config/rmv-capital.config.json`:

- `authString`: sello de licencia esperado.
- `licensePath`: ubicación del archivo `LICENSE.RMV`.
- `persistencePaths`: rutas de persistencia triple.
- `localNodeUri`: endpoint opcional para firma local.
- `mode`: debe permanecer en `simulation` salvo que exista una integración real, legal y auditada.
