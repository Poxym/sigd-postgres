# Integración vigente con Django

Esta revisión sustituye las indicaciones anteriores sobre un proxy Node y `sigd_control`. El sistema actual de Carlos usa Django nativo y el esquema `public`.

Seguir el [README](../README.md) y el [ADR-010 versión 2](adr/ADR-010_Compatibilidad_BD_Django.pdf). Aplicar las migraciones originales del sistema mediante `tools/migrate_chen.py` y después las extensiones Chen del mismo comando. `DATABASE_URL` debe apuntar a la misma base que las variables `POSTGRES_*` del sistema.

No cambiar el repositorio del sistema, duplicar usuarios, usar migraciones ficticias o aplicar los SQL Node anteriores sobre la misma base. El migrador comprueba el contrato y rechaza una instalación que corresponda a otro esquema.

Referencia verificada: `Poxym/sigd-sistema@d41488fd297aaa5c2792ed1653f1ababdc5a5e02` (rama `administracion/usuarios-completo`, PR #14 de `sigd-sistema`). Django crea además las 8 tablas del alta de usuarios (ver README). Evidencia local: [`docs/evidencia/verification-2026-12-06.json`](evidencia/verification-2026-12-06.json), 91 comprobaciones con `--exercise` sobre una base `test_` en PostgreSQL 17. La anterior, contra `caf82b1`: [PostgreSQL 17 y suite original de 69 pruebas](https://github.com/Poxym/sigd-postgres/actions/runs/46660459688).
