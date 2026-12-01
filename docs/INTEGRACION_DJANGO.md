# Integración vigente con Django

Esta revisión sustituye las indicaciones anteriores sobre un proxy Node y `sigd_control`. El sistema actual de Carlos usa Django nativo y el esquema `public`.

Seguir el [README](../README.md) y el [ADR-010 versión 2](adr/ADR-010_Compatibilidad_BD_Django.pdf). Aplicar las migraciones originales del sistema mediante `tools/migrate_chen.py` y después las extensiones Chen del mismo comando. `DATABASE_URL` debe apuntar a la misma base que las variables `POSTGRES_*` del sistema.

No cambiar el repositorio del sistema, duplicar usuarios, usar migraciones ficticias o aplicar los SQL Node anteriores sobre la misma base. El migrador comprueba el contrato y rechaza una instalación que corresponda a otro esquema.

Referencia verificada: `Poxym/sigd-sistema@caf82b1cea515dde98820d5b0dd2b71686c097d7`. Evidencia: [PostgreSQL 17 y suite original de 69 pruebas](https://github.com/Poxym/sigd-postgres/actions/runs/46660459688).
