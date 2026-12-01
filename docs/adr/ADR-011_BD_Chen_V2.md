# Portada

## ADR-011

## Modelo relacional basado en Chen V2

REGISTRO DE DECISIÓN ARQUITECTÓNICA · Versión 2.0 · 01/12/2026

PROYECTO: Sistema de Gestión Docente (SIGD), Universidad del Istmo, campus Tehuantepec.

RESPONSABLE DE ESTA REVISIÓN: The Seven. Alcance: PostgreSQL, trazabilidad del modelo E-R y documentación propia.

ESTADO: Implementación técnica verificada contra el backend actual. Las propuestas de Reportes y la fórmula institucional de avance permanecen abiertas; no se presentan como acuerdos aprobados.

Este documento sustituye el modelo integrado anterior de 58 tablas como objetivo de instalación. La referencia obligatoria es SIGD_Modelo_ER_Chen-V2.pdf. El ADR-006 se utiliza como ejemplo de organización: contexto y problema, decisión propuesta, alternativas y consecuencias.

| Concepto | Resultado |
| --- | --- |
| Fuente | 8 páginas · 48 entidades conceptuales |
| Transformación física | 55 tablas de negocio: 48 entidades + 7 relaciones normalizadas |
| Responsabilidad | 4 tablas del núcleo creadas por Django + 51 tablas adicionales |
| Integridad | 81 FK Chen instaladas, además de las FK del núcleo Django |
| Repositorio | Poxym/sigd-postgres · modelo/chen-v2/schema.json |
| Referencia del sistema | caf82b1cea515dde98820d5b0dd2b71686c097d7 |

El PDF fuente se conserva íntegro en modelo/chen-v2 junto con su SHA-256. La matriz de trazabilidad indica la página de cada entidad. El diccionario de columnas permite revisar tipos, nulabilidad, valores por defecto, claves y correspondencia con la fuente.

# 1. Contexto y problema

Los cuatro módulos necesitan compartir periodos, personas, estructura académica y documentos sin duplicar significados. El Chen V2 contiene relaciones M:N, entidades asociativas, una especialización de Documento Docente y una entidad débil de versiones. Convertir solamente los rectángulos en tablas y añadir claves al azar perdería parte del modelo.

Además, el sistema vigente ya usa users, roles, role_assignments y periods con migraciones Django. El diseño físico debe representar el Chen y respetar esos contratos. La pregunta de este ADR es qué transformación conserva identidad, cardinalidad e historia y cómo se comprueba esa transformación contra el código existente.

## Drivers / restricciones clave

| Driver | Criterio |
| --- | --- |
| DR1. Fidelidad | 48 entidades identificadas por nombre y página; M:N resueltas explícitamente. |
| DR2. Identidad e historia | Una persona, roles con vigencia, versiones y snapshots inmutables. |
| DR3. Consistencia documental | Plan e Informe comparten documento; el Informe sigue un Plan y una versión aprobada concretos. |
| DR4. Configuración | Rubros, actividades, campos y opciones se almacenan como datos versionables. |
| DR5. Integración | Tipos y nombres compatibles con el Django de Carlos; ninguna edición del sistema. |
| DR6. Decisiones honestas | Separar lo explícito en Chen, la transformación técnica y lo pendiente de acuerdo. |

La fuente más reciente cambia una decisión del ADR-006: Carrera se relaciona M:N con Campus. La tabla career_campuses conserva esa cardinalidad. La autorrelación anterior_id representa sucesión de carreras y no sustituye ni convierte esa relación en una adscripción exclusiva a un campus.

# 2. Decisión propuesta: relaciones y claves

| Elemento de Chen | Decisión física y regla |
| --- | --- |
| Carrera-Campus M:N | career_campuses con par único. La asignación de rol con campus y carrera debe referirse a una combinación existente. |
| Usuario-Docente | teachers.usuario_id único. Docente complementa al Usuario; una jefatura se representa con una asignación de rol, no con otra persona. |
| Rol-Permiso M:N | role_permissions con par único. Vigencias en role_assignments; rol marcado es_unico excluye nombramientos simultáneos en el mismo alcance. |
| Versión Documento débil | document_versions usa PK(documento_id, numero). reviews y activity_reports tienen referencias compuestas a la versión concreta. |
| Documento / Plan / Informe | documents concentra atributos comunes. work_plans y activity_reports comparten su PK con el documento. Trigger diferible impone especialización total y disjunta al confirmar la transacción. |
| Plan-Informe 1:1 | activity_reports.plan_documento_id es único. La versión seguida debe estar aprobada y coincidir en docente y periodo. |
| Catálogo Versión / Snapshot | catalog_versions pertenece a periodo. catalog_snapshots pertenece de forma única a documento y referencia su versión de origen; su contenido se congela. |
| Asignación Materia se sustituye | anterior_id único conserva la autorrelación 1:1. Se prohíben ciclos; el historial conserva fechas y motivo. |
| Registro Actividad proviene | origen_id admite varios registros descendientes y prohíbe ciclos. No se impone unicidad que reduciría el 1:N. |

Los checks locales expresan rangos y fechas. Las FK se indexan y varias son diferibles para insertar un agregado documental completo dentro de una transacción. Que una FK sea diferible no la vuelve opcional: al confirmar, todo el conjunto debe ser coherente. El PDF físico y el diccionario son auxiliares; el SQL ejecutado es la definición efectiva de las restricciones.

# 2. Decisión propuesta: configuración y derivados

| Concepto | Transformación y límite |
| --- | --- |
| Configuración Rubro | Entidad asociativa de periodo y rubro, con orden y letra derivada en vista. |
| Opciones seleccionadas | selected_options resuelve M:N entre valor capturado y opción. La opción debe pertenecer al campo del valor. |
| Actividad / Tipo Evidencia | activity_evidence_types conserva el atributo obligatorio de la relación. No se pierde al crear la tabla puente. |
| Consulta: parámetros | query_parameters normaliza el atributo multivaluado. registered_queries conserva la consulta y su validación. |
| Panel / Indicador / Rol | panel_indicators conserva orden; panel_roles conserva visibilidad. Los vínculos con identidad son propuesta de Reportes pendiente de acuerdo, como advierte el Chen. |
| Sesión | sessions vincula contexto de usuario/rol con una sesión Django existente. Es una extensión de contexto, no un almacén de contraseñas ni otro login. No la rellena el sistema actual por sí solo. |
| Evidencia | Metadatos y referencia de almacenamiento; tamaño físico en bytes, vista en KB = bytes / 1024. El binario no se guarda en PostgreSQL. |

Los atributos derivados no se vuelven campos editables: carga semanal del docente, año y nombre del periodo, letra del rubro, versión del Plan, reprobados y porcentajes se consultan en vistas. Para los resultados se congela alumnos_inscritos al registrar el curso, de modo que una modificación posterior del grupo no altere el denominador del Informe.

Reprobación global = 100 × suma(inscritos_snapshot - alumnos_aprobados) / suma(inscritos_snapshot). Se pondera por matrícula; no se promedian porcentajes de grupos con tamaños distintos. Un denominador cero produce NULL. El porcentaje de avance del Informe figura como derivado en Chen, pero la fuente no define su fórmula: queda pendiente y no se inventa una regla ni una columna de captura.

# 2. Decisión propuesta: integridad e historia

Un documento debe tener un snapshot y exactamente la especialización correspondiente a su tipo. Al pasar a ENVIADO, APROBADO o DEVUELTO debe contar con una versión congelada. APROBADO requiere revisión aprobatoria. Las versiones, snapshots y eventos de bitácora se conservan sin actualizaciones o eliminaciones ordinarias.

El catálogo publicado o referenciado no cambia de contenido. Se crea otra versión para cambios posteriores. La revisión apunta a una versión débil existente y a una asignación de rol vigente; se rechaza la autorrevisión y la devolución sin comentario. El Informe conserva la versión del Plan que siguió, evitando que una versión posterior cambie retrospectivamente su referencia.

| Regla | Mecanismo |
| --- | --- |
| Identidad y cardinalidad | PK, UNIQUE y FK; claves compuestas para versión; pares únicos en puentes. |
| Ámbitos | FK campus/carrera contra el puente M:N; referencias a usuario y rol nativos. |
| Especialización total/disjunta | Constraint triggers diferibles sobre documento y subtipos. |
| Historia | Triggers de inmutabilidad; nuevas filas para nuevas versiones. |
| Valores de campo | FK y triggers que comprueban la actividad, el campo y la pertenencia de opción. |
| Resultados de curso | Check de aprobados entre cero e inscritos congelados; vistas para derivados. |
| Sucesión y origen | Triggers recursivos que rechazan ciclos en carrera, asignación y registro. |

La BD protege la integridad de los datos, pero no reemplaza la autorización de cada endpoint. Las tablas de permisos, paneles y catálogos preparan el contrato de persistencia; sus servicios y pantallas corresponden al trabajo de cada módulo. Tampoco se afirma una cobertura de concurrencia o rendimiento productivo por haber pasado pruebas funcionales en CI.

# 3. Alternativas consideradas

| Alternativa | Motivo de descarte o aceptación |
| --- | --- |
| A. Reutilizar sin cambios las 58 tablas previas | El número de tablas no demuestra fidelidad. Ese modelo no conserva varias decisiones explícitas de Chen V2 y parte del contrato Node anterior. |
| B. Carrera con campus_id directo | Reduce una relación M:N a N:1. Se descarta aunque aparezca en el contexto del ADR-006. |
| C. Snapshot = versión del catálogo | Confunde una publicación compartida con la copia histórica de un documento. Impide conservar ambos conceptos de la fuente. |
| D. UUID independiente para cada versión | Oculta la clave parcial numero y la dependencia identificadora. Se elige PK(documento_id,numero). |
| E. Una sola tabla ancha para Plan e Informe | Exige muchos campos nulos y dificulta preservar la especialización. Se eligen subtipos con PK compartida y validación al commit. |
| F. Guardar porcentajes capturados | Admite contradicciones con los conteos y cambia la historia si el grupo se modifica. Se eligen denominadores congelados y vistas. |
| G. Guardar todo en JSON | JSONB sirve para contenido congelado o valores variables; no reemplaza identidades, relaciones, claves ni restricciones del modelo. |
| H. Elegida: transformación explícita y trazable | Las entidades se mapean a tablas y las relaciones multivaluadas a puentes. Los refinamientos técnicos y las decisiones pendientes se documentan. |

Los UUID se conservan como texto de longitud 36 por compatibilidad con el backend existente, en lugar de cambiar sus modelos al tipo PostgreSQL uuid. La decisión evita modificar el sistema; sus costos de espacio e índices son asumidos para esta revisión.

# 4. Consecuencias e impacto

## Fortalezas

La fuente y el modelo físico pueden compararse entidad por entidad. El acceso actual de Carlos sigue funcionando; las nuevas relaciones impiden huérfanos y contradicciones documentales. La historia del Plan y del Informe puede consultarse sin depender del catálogo que esté vigente en ese momento.

## Costos y mitigación

La captura de un documento exige una transacción que cree documento, snapshot y subtipo antes de confirmar. Las migraciones futuras del sistema deben revisarse contra las extensiones. La flexibilidad de campos exige validación por tipo y reglas del catálogo en cada servicio. El modelo prepara esa persistencia, pero no da por implementados todos los flujos de los módulos.

El carácter propuesto de los vínculos de Reportes debe revisarse con su responsable antes de tratarlos como un acuerdo institucional. La fórmula de avance, las políticas de autorización y los umbrales finales deben ratificarse. La opción de contexto sessions requiere que un módulo la alimente si necesita persistir la selección de rol.

## Validación y evidencia

Se aplicaron las migraciones sobre PostgreSQL 17 y se ejecutó el backend original sin editarlo. Pasaron las 8 pruebas del modelo, el recorrido de API y SQL y las 69 pruebas nativas de Django. El recorrido comprueba Plan aprobado, Informe ligado a versión, M:N Campus-Carrera, snapshots, reprobación ponderada y rechazos de datos inválidos.

La matriz siguiente enumera las 48 entidades y las 7 relaciones auxiliares. El archivo modelo/chen-v2/diccionario.csv enumera todas las columnas, no solamente las claves. El esquema JSON declara procedencia y derivados. Las migraciones SQL, sus checksums y evidence/verification.json permiten comprobar qué se instaló realmente.

Fuente SHA-256: 2e2d36f0894eb35051fb6535304a35d2358a90447b14e46ea33a12355d25866a. Backend verificado: caf82b1cea515dde98820d5b0dd2b71686c097d7. Ejecución reproducible: https://github.com/Poxym/sigd-postgres/actions/runs/46660459688. No se afirma instalación en producción ni aprobación interequipos a partir de una prueba técnica.

# Anexo A. Trazabilidad de entidades · 1

Cada fila corresponde a una entidad explícita del Chen V2. Página: ubicación en el PDF fuente. Django conserva la creación del núcleo; las restantes tablas se añaden desde PostgreSQL.

| Entidad Chen | Pág. | Tabla física | Gestión |
| --- | --- | --- | --- |
| ACTIVIDAD ACADÉMICA | 5 | activities | SQL Chen |
| ADSCRIPCIÓN DOCENTE | 3 | affiliations | SQL Chen |
| ASIGNACIÓN MATERIA | 4 | teaching_assignments | SQL Chen |
| ASIGNACIÓN ROL | 3 | role_assignments | Django |
| ASIGNATURA PLAN | 4 | curriculum_subjects | SQL Chen |
| BITÁCORA | 3 | audit_events | SQL Chen |
| CAMPUS | 4 | campuses | SQL Chen |
| CARRERA | 4 | careers | SQL Chen |
| CATEGORÍA DOCENTE | 3 | teacher_categories | SQL Chen |
| CATÁLOGO SNAPSHOT | 6 | catalog_snapshots | SQL Chen |
| CATÁLOGO VERSIÓN | 6 | catalog_versions | SQL Chen |
| CLASIFICACIÓN ACTIVIDAD | 5 | activity_classifications | SQL Chen |
| CONFIGURACIÓN ACTIVIDAD | 5 | activity_configuration | SQL Chen |
| CONFIGURACIÓN RUBRO | 5 | rubric_configuration | SQL Chen |
| CONSULTA REGISTRADA | 8 | registered_queries | SQL Chen |
| CURSO IMPARTIDO | 7 | course_results | SQL Chen |

# Anexo A. Trazabilidad de entidades · 2

Cada fila corresponde a una entidad explícita del Chen V2. Página: ubicación en el PDF fuente. Django conserva la creación del núcleo; las restantes tablas se añaden desde PostgreSQL.

| Entidad Chen | Pág. | Tabla física | Gestión |
| --- | --- | --- | --- |
| DEFINICIÓN CAMPO | 5 | field_definitions | SQL Chen |
| DISTINCIÓN | 3 | distinctions | SQL Chen |
| DOCENTE | 3 | teachers | SQL Chen |
| DOCUMENTO DOCENTE | 6 | documents | SQL Chen |
| EVIDENCIA | 6 | evidence | SQL Chen |
| GRADO ESTUDIO | 3 | degrees | SQL Chen |
| GRUPO | 4 | groups | SQL Chen |
| INDICADOR | 8 | indicators | SQL Chen |
| INFORME ACTIVIDAD | 7 | activity_reports | SQL Chen |
| MATERIA | 4 | subjects | SQL Chen |
| NOTIFICACIÓN | 3 | notifications | SQL Chen |
| OBSERVACIÓN | 6 | observations | SQL Chen |
| OPCIÓN CAMPO | 5 | field_options | SQL Chen |
| PANEL | 8 | panels | SQL Chen |
| PERIODO ACADÉMICO | 4 | periods | Django |
| PERIODO CAPTURA | 4 | capture_windows | SQL Chen |

# Anexo A. Trazabilidad de entidades · 3

Cada fila corresponde a una entidad explícita del Chen V2. Página: ubicación en el PDF fuente. Django conserva la creación del núcleo; las restantes tablas se añaden desde PostgreSQL.

| Entidad Chen | Pág. | Tabla física | Gestión |
| --- | --- | --- | --- |
| PERMISO | 3 | permissions | SQL Chen |
| PLAN DE TRABAJO | 7 | work_plans | SQL Chen |
| PLAN ESTUDIO | 4 | study_plans | SQL Chen |
| PROYECTO | 6 | projects | SQL Chen |
| REGISTRO ACTIVIDAD | 6 | activity_records | SQL Chen |
| REVISIÓN | 6 | reviews | SQL Chen |
| ROL | 3 | roles | Django |
| RUBRO ACADÉMICO | 5 | rubrics | SQL Chen |
| SECCIÓN DOCUMENTO | 6 | document_sections | SQL Chen |
| SEMESTRE PLAN | 4 | curriculum_semesters | SQL Chen |
| SESIÓN | 3 | sessions | SQL Chen |
| TIPO EVIDENCIA | 5 | evidence_types | SQL Chen |
| UNIVERSIDAD | 4 | universities | SQL Chen |
| USUARIO | 3 | users | Django |
| VALOR CAMPO | 6 | field_values | SQL Chen |
| VERSIÓN DOCUMENTO | 6 | document_versions | SQL Chen |

# Anexo B. Relaciones normalizadas y derivados

| Tabla auxiliar | Relación conservada |
| --- | --- |
| career_campuses | Carrera-Campus M:N; par único |
| role_permissions | Rol-Permiso M:N; par único |
| activity_evidence_types | Actividad-Tipo Evidencia M:N; atributo obligatorio |
| selected_options | Valor Campo-Opción Campo M:N |
| panel_indicators | Panel-Indicador M:N; atributo orden |
| panel_roles | Panel-Rol M:N; visibilidad propuesta |
| query_parameters | Parámetros multivaluados de Consulta Registrada |

## Derivados e interpretaciones explícitas

USUARIO · nombre: nombres + primer_apellido + segundo_apellido (compuesto).

DOCENTE · horas semana: chen_docente_carga.horas_semana, SUM de asignaciones vigentes.

PERIODO ACADÉMICO · año inicio: periods.anio_inicio, generado desde inicio.

PERIODO ACADÉMICO · ciclo: periods.ciclo, ampliación nullable para la API actual.

PERIODO ACADÉMICO · nombre: chen_periodos.nombre; clave existente es el nombre visible contractual.

ASIGNACIÓN ROL · estado, alcance, número oficio: chen_asignaciones_rol.estado_vigencia, alcance generado, numero_oficio.

ROL · descripción, es único: roles.descripcion, es_unico.

CONFIGURACIÓN RUBRO · letra: chen_configuracion_rubro.letra, derivada del orden (A-Z cuando aplica).

PLAN DE TRABAJO · versión, versión enviada: chen_plan_versiones, MAX(numero) de la entidad débil.

CURSO IMPARTIDO · reprobados, porcentaje reprobación: chen_resultados_curso, usando inscritos_snapshot; NULL si denominador cero.

INFORME ACTIVIDAD · reprobación global: chen_reprobacion_informe, ponderada por inscritos.

INFORME ACTIVIDAD · porcentaje avance: derivado; fórmula institucional no definida en Chen; no se inventa columna de captura.

CONSULTA REGISTRADA · parámetros: query_parameters, atributo multivaluado normalizado.

EVIDENCIA · tamaño kb: tamano_bytes / 1024.0; unidad explícita.

Los elementos técnicos de Django (sesión, desafíos, autenticación, migraciones) y chen_migrations son infraestructura. No se suman a las 55 tablas de negocio ni se presentan como nuevas entidades del Chen.
