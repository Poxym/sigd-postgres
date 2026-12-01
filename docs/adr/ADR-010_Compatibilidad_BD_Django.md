# Portada

## ADR-010

## Compatibilidad de la base de datos con el sistema Django

REGISTRO DE DECISIÓN ARQUITECTÓNICA · Versión 2.0 · 01/12/2026

PROYECTO: Sistema de Gestión Docente (SIGD), Universidad del Istmo, campus Tehuantepec.

RESPONSABLE DE ESTA REVISIÓN: The Seven. Alcance autorizado: repositorio de PostgreSQL y documentación propia.

ESTADO: Implementado en la rama de base de datos y verificado técnicamente en CI. La validación institucional de reglas propuestas continúa pendiente; este documento no atribuye aprobación a los otros equipos.

Esta revisión sustituye la propuesta anterior de compatibilidad mediante un gateway Node y un esquema separado. El sistema actual de Carlos autentica directamente con Django; la base debe respetar ese contrato.

| Dato de control | Valor |
| --- | --- |
| Sistema de referencia | Poxym/sigd-sistema · caf82b1cea515dde98820d5b0dd2b71686c097d7 |
| Destino de los cambios | Poxym/sigd-postgres · bd/chen-v2-carlos |
| Fuente conceptual obligatoria | SIGD_Modelo_ER_Chen-V2.pdf · 8 páginas · 48 entidades |
| Documentos relacionados | ADR-006: estructura editorial de referencia. ADR-011 v2: decisiones del modelo relacional. |
| Presentación | Hoja blanca, texto negro y logo propio. Sin la paleta ni los datos de contacto de Nexora. |

La compatibilidad se afirma para la revisión identificada del backend y PostgreSQL 17. No equivale a un despliegue en la base de producción ni a afirmar que los módulos aún pendientes del sistema ya tienen sus pantallas y controladores terminados.

# 1. Contexto y problema

Carlos terminó la integración del sistema sobre Angular y Django. La base de datos preparada anteriormente partía de un contrato Node con otros nombres de columnas. Ambas variantes pueden usar nombres como users o periods, pero representan estructuras diferentes. Conectar una al backend de la otra produciría errores al entrar, guardar usuarios o crear periodos.

El problema que resuelve este ADR es cómo completar el modelo Chen V2 en PostgreSQL sin modificar el código del sistema, duplicar identidades ni romper sus migraciones. Se conserva la autoridad de Django sobre el núcleo ya implementado y se añaden las entidades de negocio mediante migraciones de base de datos.

## Drivers / restricciones clave

| Driver | Criterio verificable |
| --- | --- |
| DR1. Contrato vigente | Usar las columnas, claves, tipos, rutas y migraciones originales de Carlos. |
| DR2. Modelo obligatorio | Representar las 48 entidades y las relaciones del Chen V2; explicar cada transformación física. |
| DR3. Identidad única | Una persona, un usuario y una contraseña Django; conservar roles, fechas y sesiones nativas. |
| DR4. Historia | Congelar versiones, catálogos y evidencias de decisiones sin reescribir antecedentes. |
| DR5. Cambio acotado | Todas las modificaciones se publican en sigd-postgres. El repositorio del sistema se usa en solo lectura. |
| DR6. Reproducibilidad | Migraciones con checksum, pruebas sobre PostgreSQL real y huellas del código utilizado. |

Precedencia: el ADR-006 aporta la forma del documento y el contexto compartido; el Chen V2 gobierna el modelo de datos de esta revisión. Por eso Carrera-Campus se implementa M:N aunque el ADR-006 describía una carrera en un solo campus. La diferencia queda documentada, no se oculta mediante una FK directa incompatible.

# 2. Decisión propuesta: contrato nativo

Adoptar una sola base PostgreSQL y el esquema public que espera el Django actual. Ejecutar primero las migraciones originales de Carlos y después las extensiones Chen del repositorio de base de datos. No se crea otro conjunto de usuarios ni se usa el gateway legado en el recorrido actual.

| Objeto | Autoridad y correspondencia |
| --- | --- |
| users | Django: id string UUID v7, correo, numero_empleado, nombres y apellidos, password y flags nativos. El hash se conserva. |
| roles | Django: codigo, nombre, activo. Chen añade descripcion y es_unico con valores iniciales compatibles. |
| role_assignments | Django: usuario_id, rol_id, inicio, fin, campus_id y carrera_id. Chen añade numero_oficio, alcance derivado y relaciones con estructura académica. |
| periods | Django: clave, inicio, fin y parámetros de carga. Chen añade anio_inicio derivado y ciclo nullable para conservar la creación de periodos por la API vigente. |
| django_session / verification_challenges | Persistencia técnica de Django para sesiones y desafíos. No se reemplaza ni se duplica la autenticación. |
| 51 tablas adicionales | Entidades y relaciones de negocio Chen, administradas por las migraciones SQL de este repositorio. |

Los identificadores de las extensiones se almacenan como varchar(36), compatibles con los strings UUID v7 que genera el backend. La función chen_uuid7 proporciona un valor por defecto a las inserciones SQL. La versión débil del documento usa (documento_id, numero), no un UUID sustituto que borre su identidad conceptual.

Las cuatro tablas de negocio nativas y las 51 adicionales suman 55. Las tablas técnicas de Django y chen_migrations no se incluyen en ese total. Los nombres ingleses de tabla son físicos; el diccionario conserva la entidad y los atributos del Chen en español.

# 2. Decisión propuesta: conexión y ejecución

DATABASE_URL del repositorio PostgreSQL debe apuntar al mismo servidor, base y usuario que POSTGRES_HOST, POSTGRES_PORT, POSTGRES_DB, POSTGRES_USER y POSTGRES_PASSWORD del sistema. Desde el host el puerto publicado suele ser localhost:5432; dentro de la red Compose del sistema el host es db. No se levantan dos servidores distintos para un mismo recorrido.

| Paso | Operación |
| --- | --- |
| 1. Preparar | Respaldar la base existente y disponer del checkout de Carlos en la revisión verificada. Instalar requirements.txt del repositorio PostgreSQL. |
| 2. Validar origen | SIGD_SYSTEM_DIR apunta al sistema en solo lectura. system-contract.json compara las huellas de modelos y migraciones críticas. Si cambian, detener y revisar el contrato. |
| 3. Migrar | python tools/migrate_chen.py: bloqueo asesor, preflight del contrato, manage.py migrate original y SQL 001, 002 y 003 en orden. |
| 4. Verificar | python tools/verify_chen.py inventaría las columnas y FK sin insertar datos sintéticos. El recorrido --exercise se reserva a bases de prueba autorizadas por nombre y variable. |
| 5. Operar | Arrancar el sistema con su configuración original y la misma base. Conservar la evidencia y el respaldo. |

Cada archivo SQL se registra con SHA-256. Repetir el migrador omite lo ya aplicado; cambiar el contenido de una migración aplicada causa rechazo. Las nuevas reglas se incorporan mediante una migración posterior. Se usa una transacción por archivo; un fallo revierte ese archivo y exige revisar el motivo antes de continuar.

Si public.users o public.periods pertenece al contrato Node anterior, el migrador se detiene antes de ejecutar las migraciones de Django. No renombra, elimina ni transforma datos de personas a ciegas. Esa instalación requiere una base Django/Chen separada y un traslado revisado de datos. No se usa --fake-initial ni se altera django_migrations para aparentar compatibilidad.

# 3. Alternativas consideradas

| Alternativa | Evaluación y motivo de descarte |
| --- | --- |
| A. Adaptar el sistema al esquema Node | Obligaría a cambiar el trabajo terminado de Carlos, modelos y autenticación. Contradice DR1, DR3 y DR5. |
| B. Mantener dos identidades y sincronizarlas | Duplicaría contraseñas, sesiones y asignaciones de rol. Un login podría funcionar contra una base y los documentos contra otra. Se descarta por DR3. |
| C. Volver al proxy Node desde Django | Es una arquitectura anterior a la implementación vigente. Añade una dependencia que el login nativo ya no necesita. |
| D. Crear todo en sigd_control | El ORM actual consulta public. Cambiar search_path o sus modelos introduciría una traducción y volvería ambiguo el dueño de los datos. |
| E. Sobrescribir users y periods con SQL propio | Aunque los nombres coincidan, se perdería el contrato de migraciones y podrían quedar hashes o columnas incompatibles. |
| F. Registrar migraciones ficticias | Ocultaría diferencias en vez de resolverlas. Impide confiar en el historial y en la reproducción del despliegue. |
| G. Elegida: núcleo Django + extensiones Chen | Conserva lo que funciona, añade las relaciones faltantes en BD y permite probar el backend original sin editarlo. |

El Node legado permanece identificado como legado en el repositorio de base de datos para conservar antecedentes. Sus comandos y SQL no participan en la instalación Chen por defecto. Ejecutar la instalación antigua sobre la misma base del sistema actual no es una vía de actualización válida.

La alternativa elegida tiene un costo: futuras migraciones de Django deben revisarse contra las FK, índices, columnas añadidas y triggers Chen. La manifestación explícita de esa dependencia es preferible a una compatibilidad supuesta y sin pruebas.

# 4. Consecuencias e impacto

## Fortalezas

El acceso conserva el contrato original del sistema y el modelo Chen dispone de integridad referencial real. Un Informe puede seguir la versión aprobada del Plan; los catálogos congelados y los resultados derivados conservan su referencia histórica. La prueba de integración usa el backend original, no un sustituto que solamente imita sus respuestas.

## Verificación realizada

| Evidencia | Resultado y alcance |
| --- | --- |
| Modelo | 8 pruebas estáticas: fuente, 48 entidades, claves y mapeos principales. |
| PostgreSQL 17 | Migraciones nativas y Chen aplicadas; inventario de 55 tablas de negocio y 81 FK Chen, además de las FK nativas. |
| API real de Carlos | CSRF, acceso, perfil, sesión persistida, salida, activación y recuperación de contraseña; creación de periodo por administrador. Correo de prueba en memoria. |
| Integridad | Recorrido Plan-Revisión-Informe; rechazo de huérfanos, autorrevisión, modificación de snapshots/versiones y resultados imposibles. |
| Suite original | 69 pruebas Django ejecutadas sobre PostgreSQL con las extensiones instaladas. |
| Conservación | Reejecución sin cambiar ID ni hash de usuario; huellas de origen y git diff del sistema sin cambios. |

## Costos, límites y mitigación

La evidencia corresponde a una base CI aislada. No prueba el SMTP productivo, secretos del servidor, políticas institucionales aún no acordadas ni carga concurrente de producción. No se afirma haber desplegado sobre una base privada a la que no se accedió. Se aporta el migrador para aplicar exactamente la misma revisión sobre la instancia real tras el respaldo operativo.

En el checkout revisado, identidad y periodos tienen implementación nativa; varias rutas de Plan, Informe y Reportes siguen pendientes. Preparar sus tablas no crea automáticamente sus controladores o pantallas. La entidad sessions de contexto Chen es opcional y el sistema actual no la rellena automáticamente. Los vínculos de Reportes con usuarios y roles conservan el carácter propuesto señalado en la fuente.

Evidencia reproducible: https://github.com/Poxym/sigd-postgres/actions/runs/46660459688. Archivos: tools/verify_chen.py, tools/chen_test_runner.py y modelo/chen-v2/system-contract.json. Fuente conceptual SHA-256: 2e2d36f0894eb35051fb6535304a35d2358a90447b14e46ea33a12355d25866a.
