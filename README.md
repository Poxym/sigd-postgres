# SIGD · PostgreSQL basado en Chen V2

Base de datos compatible con el Django nativo de Carlos, verificada contra `Poxym/sigd-sistema@caf82b1cea515dde98820d5b0dd2b71686c097d7`. El código del sistema se utiliza en **solo lectura**. Todos los cambios de esta revisión pertenecen a este repositorio.

La fuente obligatoria es [SIGD_Modelo_ER_Chen-V2.pdf](modelo/chen-v2/SIGD_Modelo_ER_Chen-V2.pdf): 48 entidades representadas mediante 55 tablas de negocio, de las cuales 4 son creadas por Django y 51 se añaden aquí. Las tablas técnicas de Django no forman parte de ese conteo. Las migraciones Chen instalan 81 FK adicionales a las nativas.

- [ADR-010: compatibilidad con el sistema](docs/adr/ADR-010_Compatibilidad_BD_Django.pdf).
- [ADR-011: transformación relacional del Chen](docs/adr/ADR-011_BD_Chen_V2.pdf).
- [Modelo canónico](modelo/chen-v2/schema.json), [trazabilidad por entidad y página](modelo/chen-v2/trazabilidad.csv) y [diccionario de columnas](modelo/chen-v2/diccionario.csv).
- [Diagrama físico en PDF vectorial](docs/diagramas/SIGD_ER_Chen_V2.pdf) y [SVG ampliable](docs/diagramas/SIGD_ER_Chen_V2.svg). Muestran claves y FK de las 55 tablas; cardinalidades y reglas completas en ADR-011 y SQL. El Chen fuente conserva la notación conceptual original.
- [Prueba real de integración](https://github.com/Poxym/sigd-postgres/actions/runs/46660459688): PostgreSQL 17, recorrido de API/SQL y las 69 pruebas originales de Django, sin editar el sistema.

## Conectar a la base del sistema actual

Usar **la misma instancia y base de datos de Carlos**. No iniciar otro PostgreSQL en paralelo. Tener un respaldo de la instancia existente y el checkout del sistema junto a este repositorio, con el contrato indicado arriba.

Requisitos: Python 3.13 y PostgreSQL 17. Instalar `python -m pip install -r requirements.txt`. Para el host local se usa el puerto publicado; en la red del Compose del sistema el host es `db`. Usar las credenciales reales de la instalación, sin guardarlas en Git.

Ejemplo en PowerShell, desde este repositorio:

```powershell
$env:SIGD_SYSTEM_DIR = '../sigd-sistema'
# Definir DATABASE_URL mediante el entorno de la instalación.
# Debe representar los mismos POSTGRES_DB/USER/PASSWORD/HOST/PORT del sistema.
python tools/migrate_chen.py
python tools/verify_chen.py
```

También están disponibles `npm run migrate` y `npm run check`; usan `SIGD_PYTHON` si se necesita indicar la ruta de Python. El wrapper Node carga `.env`; al invocar Python directamente hay que exportar las variables al entorno. `.env.example` muestra los nombres y una URL de ejemplo, no las credenciales productivas.

El migrador comprueba las huellas de los modelos y migraciones críticos del backend, ejecuta sus migraciones originales y después `migrations/chen/001..003`. Usa bloqueo asesor, transacciones por archivo y checksums en `chen_migrations`. Repetirlo conserva las identidades y contraseñas. No editar un SQL que ya fue aplicado: añadir una migración nueva.

Si `public.users` o `public.periods` corresponde al contrato Node anterior, el proceso **se detiene antes de migrar**. No borra ni renombra tablas, no importa datos automáticamente y no registra migraciones ficticias. Esa base necesita un traslado revisado a una instancia Django/Chen separada. No mezclar `migrations/001_schema.sql` o `002_django_control.sql` con el recorrido actual.

El `compose.yaml` de este repositorio se reserva para una **base aislada**. Su perfil `migrate` monta el sistema en solo lectura. No es el comando para añadir un segundo servidor a la instalación de Carlos.

## Propiedad y reglas de integración

Django conserva `users`, `roles`, `role_assignments`, `periods`, `django_session` y `verification_challenges`, con sus tipos, hashes y endpoints originales. Desde la rama `bd/tablas-de-usuarios-en-django`, Django también crea las 8 tablas que usa el alta de usuarios: `universities`, `campuses`, `careers`, `career_campuses`, `teacher_categories`, `teachers`, `affiliations` y `audit_events`, con los mismos nombres, columnas, únicos y CHECK de Chen V2; `001_chen_v2.sql` ya no las crea ni repite sus FK, y solo les devuelve los valores por defecto de la base (`chen_uuid7()`, `'ACTIVO'`, `now()`). Las FK de las demás tablas hacia ellas, la columna `alcance`, `chen_vigencia_rol`, `chen_rol_carrera_campus` y los triggers se conservan. Las extensiones usan `public`, strings UUID v7 de 36 caracteres y FK al núcleo. No existe un segundo login ni se necesita el gateway Node para el acceso nativo.

Carrera-Campus es M:N. Cada documento tiene snapshot propio y exactamente un subtipo Plan/Informe. La versión de documento usa `(documento_id, numero)`. El Informe sigue un Plan único y la versión aprobada correspondiente. Catálogos publicados, snapshots y versiones congeladas no se reescriben. Las relaciones multivaluadas tienen tablas puente; los porcentajes se derivan de conteos con denominador congelado.

Los vínculos de Reportes con identidad conservan el carácter **propuesto** que señala Chen y requieren acuerdo de su responsable. La fórmula institucional de porcentaje de avance no está definida en la fuente y queda pendiente. La tabla `sessions` representa contexto Chen opcional ligado a `django_session`; el sistema actual no la rellena automáticamente. No modifica la autenticación de Carlos.

La preparación de la BD no implementa las pantallas o servicios pendientes de Plan, Informe o Reportes en el sistema. La evidencia prueba el contrato actual y recorridos de persistencia; no equivale a acceso a producción, envío SMTP productivo ni una certificación de carga concurrente.

## Pruebas y evidencia

`python -m unittest discover -s tests -v` verifica el modelo. El workflow `chen-v2.yml` arranca PostgreSQL 17, aplica las migraciones, ejecuta la API original y el SQL de negocio y después corre las 69 pruebas nativas sobre una base PostgreSQL con las extensiones Chen.

`python tools/verify_chen.py` realiza inventario sin crear datos sintéticos. `--exercise` requiere `SIGD_ALLOW_TEST_DATA=1` y una base terminada en `_ci` o iniciada en `test_`; crea datos de prueba y **no debe ejecutarse contra la base operativa**. El workflow conserva `evidence/verification.json` como artefacto y exige `git diff` y ausencia de archivos nuevos en el checkout del sistema.

El contrato está fijado a una revisión concreta. Si Carlos cambia modelos o migraciones, revisar la compatibilidad y renovar las huellas después de probar; no quitar la comprobación para forzar el despliegue.

## Antecedentes

`src/`, su esquema de 58 tablas, las migraciones SQL en la raíz de `migrations/` y `legacy/migrate-node.mjs` pertenecen a la arquitectura Node previa. Se conservan como antecedente y sus comandos llevan el sufijo `:legacy`. No son la fuente canónica ni el recorrido de instalación actual. El modelo actual está en `modelo/chen-v2/`, y `modelo/schema.json` replica su contenido.
