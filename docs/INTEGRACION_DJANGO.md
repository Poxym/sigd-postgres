# Integración con sigd-sistema

El esquema de negocio sigue siendo `public`, definido por `modelo/schema.json` y `001_schema.sql`: 58 tablas, 90 FK. Django no debe ejecutar sus migraciones experimentales sobre este esquema. `002_django_control.sql` crea `sigd_control`; Django lo selecciona mediante `DJANGO_DB_SCHEMA=sigd_control` y un `search_path` sin `public`.

Clonar los repositorios como carpetas hermanas. El `docker-compose.yml` de `sigd-sistema` construye `Dockerfile.migrations` de este repositorio, aplica ambas migraciones y solo después inicia el dominio y Django. El servidor PostgreSQL no necesita un puerto publicado. `DATABASE_URL` del dominio y del migrador apunta a `db:5432/sigd`; Django usa POSTGRES_DB/USER/PASSWORD/HOST/PORT y su esquema técnico.

La identidad institucional está únicamente en `public.users`, `credentials`, `role_assignments` y `sessions`. La aplicación no siembra ni autentica usuarios institucionales en las tablas experimentales de `sigd_control`. No usar `sembrar_demo` de Django para operar el sistema integrado. La semilla autorizada de desarrollo es `SIGD_DEMO=1` del dominio Node; nunca habilitarla contra datos institucionales.

Las migraciones se serializan con bloqueo consultivo de sesión y cada SQL se aplica una vez. Antes de ejecutar sobre una base existente se comprueba que `public.users` tenga el contrato canónico; una tabla creada por el esqueleto Django se rechaza con mensaje y sin reescribir ni eliminar datos. Si ocurrió esa colisión, respaldar y planificar una migración de datos específica; no aplicar `--fake-initial` como solución.

Los UUID v7 se generan en `sigd-sistema` para registros nuevos. Los identificadores históricos, incluidos UUID v4 y claves sintéticas de demostración, conservan su valor y sus FK. PostgreSQL 17 no se configura con una función inexistente de generación v7.

Ver ADR-010 y ADR-011 en `Poxym/sigd-sistema/docs/adr/`. Firebase mantiene el mismo modelo lógico como proveedor alternativo; no replica automáticamente PostgreSQL.
