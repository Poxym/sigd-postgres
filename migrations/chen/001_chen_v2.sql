-- Chen V2: 48 entidades. Núcleo nativo Django: NO CREATE/RENAME de sus tablas.

CREATE OR REPLACE FUNCTION chen_uuid7() RETURNS varchar(36) LANGUAGE plpgsql VOLATILE AS $$ DECLARE b bytea:=uuid_send(gen_random_uuid()); ms bigint:=(extract(epoch FROM clock_timestamp())*1000)::bigint; i integer; BEGIN FOR i IN 0..5 LOOP b:=set_byte(b,5-i,((ms>>(i*8))&255)::integer); END LOOP; b:=set_byte(b,6,(get_byte(b,6)&15)|112); b:=set_byte(b,8,(get_byte(b,8)&63)|128); RETURN encode(b,'hex')::uuid::text; END $$;

CREATE TABLE "permissions" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "accion" varchar(80) NOT NULL,
  "recurso" varchar(80) NOT NULL,
  "descripcion" text NOT NULL DEFAULT '',
  PRIMARY KEY ("id"),
  UNIQUE ("accion","recurso")
);

CREATE TABLE "universities" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "nombre" varchar(200) NOT NULL,
  PRIMARY KEY ("id")
);

CREATE TABLE "campuses" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "universidad_id" varchar(36) NOT NULL,
  "nombre" varchar(200) NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id")
);

CREATE TABLE "careers" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "anterior_id" varchar(36),
  "clave" varchar(40) NOT NULL,
  "nombre" varchar(200) NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id"),
  UNIQUE ("clave"),
  CHECK (anterior_id IS NULL OR anterior_id<>id)
);

CREATE TABLE "study_plans" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "carrera_id" varchar(36) NOT NULL,
  "registrado_por_id" varchar(36) NOT NULL,
  "nombre_oficial" varchar(250) NOT NULL,
  "cantidad_semestres" smallint NOT NULL,
  "creditos_totales" numeric(10,2) NOT NULL,
  "fecha_registro" date NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id"),
  CHECK (cantidad_semestres>0),
  CHECK (creditos_totales>=0)
);

CREATE TABLE "curriculum_semesters" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "plan_id" varchar(36) NOT NULL,
  "numero" smallint NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("plan_id","numero"),
  CHECK (numero>0)
);

CREATE TABLE "subjects" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "nombre" varchar(200) NOT NULL,
  "creditos" numeric(10,2) NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id"),
  CHECK (creditos>=0)
);

CREATE TABLE "curriculum_subjects" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "semestre_id" varchar(36) NOT NULL,
  "materia_id" varchar(36) NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id"),
  UNIQUE ("semestre_id","materia_id")
);

CREATE TABLE "groups" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "campus_id" varchar(36) NOT NULL,
  "semestre_id" varchar(36) NOT NULL,
  "periodo_id" varchar(36) NOT NULL,
  "clave" varchar(40) NOT NULL,
  "tipo" varchar(40) NOT NULL,
  "cupo" integer NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id"),
  UNIQUE ("periodo_id","campus_id","clave"),
  CHECK (cupo>=0)
);

CREATE TABLE "capture_windows" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "periodo_id" varchar(36) NOT NULL,
  "documento" varchar(20) NOT NULL,
  "fecha_apertura" timestamptz NOT NULL,
  "fecha_cierre" timestamptz NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ABIERTA',
  PRIMARY KEY ("id"),
  UNIQUE ("periodo_id","documento"),
  CHECK (documento IN ('PLAN','INFORME')),
  CHECK (fecha_cierre>fecha_apertura)
);

CREATE TABLE "teacher_categories" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "nombre" varchar(120) NOT NULL,
  "nivel" varchar(80) NOT NULL,
  "descripcion" text NOT NULL DEFAULT '',
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  "es_investigador" boolean NOT NULL DEFAULT false,
  PRIMARY KEY ("id")
);

CREATE TABLE "teachers" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "usuario_id" varchar(36) NOT NULL,
  "categoria_id" varchar(36) NOT NULL,
  "fecha_ingreso" date NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("usuario_id")
);

CREATE TABLE "degrees" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "usuario_id" varchar(36) NOT NULL,
  "nivel" varchar(80) NOT NULL,
  "programa" varchar(200) NOT NULL,
  "area_disciplina" varchar(200) NOT NULL,
  "institucion" varchar(200) NOT NULL,
  "estatus" varchar(40) NOT NULL,
  "fecha_obtencion" date,
  "es_maximo" boolean NOT NULL DEFAULT false,
  "cedula_profesional" varchar(80),
  "cedula_entregada" boolean NOT NULL DEFAULT false,
  "certificado_entregado" boolean NOT NULL DEFAULT false,
  PRIMARY KEY ("id")
);

CREATE TABLE "distinctions" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "docente_id" varchar(36) NOT NULL,
  "tipo" varchar(120) NOT NULL,
  "nivel" varchar(80) NOT NULL,
  "fecha_dictamen" date NOT NULL,
  "fecha_inicio" date NOT NULL,
  "fecha_fin" date,
  PRIMARY KEY ("id"),
  CHECK (fecha_fin IS NULL OR fecha_fin>=fecha_inicio)
);

CREATE TABLE "affiliations" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "docente_id" varchar(36) NOT NULL,
  "carrera_id" varchar(36) NOT NULL,
  "fecha_inicio" date NOT NULL,
  "fecha_fin" date,
  PRIMARY KEY ("id"),
  CHECK (fecha_fin IS NULL OR fecha_fin>=fecha_inicio)
);

CREATE TABLE "teaching_assignments" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "docente_id" varchar(36) NOT NULL,
  "materia_id" varchar(36) NOT NULL,
  "grupo_id" varchar(36) NOT NULL,
  "periodo_id" varchar(36) NOT NULL,
  "anterior_id" varchar(36),
  "alumnos_inscritos" integer NOT NULL,
  "horas_semana" numeric(10,2) NOT NULL,
  "fecha_inicio" date NOT NULL,
  "fecha_fin" date,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  "motivo_cambio" text,
  PRIMARY KEY ("id"),
  UNIQUE ("anterior_id"),
  CHECK (alumnos_inscritos>=0),
  CHECK (horas_semana>=0),
  CHECK (fecha_fin IS NULL OR fecha_fin>=fecha_inicio),
  CHECK (anterior_id IS NULL OR anterior_id<>id)
);

CREATE TABLE "sessions" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "session_key" varchar(40) NOT NULL,
  "usuario_id" varchar(36) NOT NULL,
  "asignacion_rol_id" varchar(36),
  "fecha_inicio" timestamptz NOT NULL,
  "fecha_fin" timestamptz,
  "ip_origen" inet,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVA',
  PRIMARY KEY ("id"),
  UNIQUE ("session_key"),
  CHECK (fecha_fin IS NULL OR fecha_fin>=fecha_inicio)
);

CREATE TABLE "audit_events" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "usuario_id" varchar(36) NOT NULL,
  "fecha_hora" timestamptz NOT NULL DEFAULT now(),
  "accion" varchar(80) NOT NULL,
  "descripcion" text NOT NULL,
  "entidad_afectada" varchar(120) NOT NULL,
  "campo_afectado" varchar(120),
  "id_registro_afectado" varchar(128) NOT NULL,
  "valor_anterior" jsonb,
  "valor_nuevo" jsonb,
  PRIMARY KEY ("id")
);

CREATE TABLE "notifications" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "usuario_id" varchar(36) NOT NULL,
  "mensaje" text NOT NULL,
  "fecha" timestamptz NOT NULL DEFAULT now(),
  "leida" boolean NOT NULL DEFAULT false,
  "modulo_origen" varchar(80) NOT NULL,
  PRIMARY KEY ("id")
);

CREATE TABLE "rubrics" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "clave" varchar(40) NOT NULL,
  "nombre" varchar(180) NOT NULL,
  "descripcion" text NOT NULL DEFAULT '',
  "eje" varchar(100) NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id"),
  UNIQUE ("clave")
);

CREATE TABLE "activities" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "clave" varchar(40) NOT NULL,
  "nombre" varchar(200) NOT NULL,
  "descripcion" text NOT NULL DEFAULT '',
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id"),
  UNIQUE ("clave")
);

CREATE TABLE "activity_classifications" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "actividad_id" varchar(36) NOT NULL,
  "rubro_id" varchar(36) NOT NULL,
  "fecha_inicio" date NOT NULL,
  "fecha_fin" date,
  PRIMARY KEY ("id"),
  CHECK (fecha_fin IS NULL OR fecha_fin>=fecha_inicio)
);

CREATE TABLE "rubric_configuration" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "periodo_id" varchar(36) NOT NULL,
  "rubro_id" varchar(36) NOT NULL,
  "en_plan" boolean NOT NULL,
  "en_informe" boolean NOT NULL,
  "orden_plan" integer NOT NULL,
  "orden_informe" integer NOT NULL,
  "obligatorio" boolean NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id"),
  UNIQUE ("periodo_id","rubro_id"),
  CHECK (orden_plan>=0),
  CHECK (orden_informe>=0)
);

CREATE TABLE "activity_configuration" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "periodo_id" varchar(36) NOT NULL,
  "actividad_id" varchar(36) NOT NULL,
  "horas_asignadas" numeric(10,2) NOT NULL,
  "peso" numeric(12,4) NOT NULL,
  "obligatorio" boolean NOT NULL,
  "en_plan" boolean NOT NULL,
  "en_informe" boolean NOT NULL,
  "orden" integer NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  "fecha_inicio" date NOT NULL,
  "fecha_fin" date,
  PRIMARY KEY ("id"),
  UNIQUE ("periodo_id","actividad_id","fecha_inicio"),
  CHECK (horas_asignadas>=0),
  CHECK (peso>=0),
  CHECK (orden>=0),
  CHECK (fecha_fin IS NULL OR fecha_fin>=fecha_inicio)
);

CREATE TABLE "field_definitions" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "actividad_id" varchar(36) NOT NULL,
  "nombre" varchar(180) NOT NULL,
  "tipo" varchar(40) NOT NULL,
  "obligatorio" boolean NOT NULL,
  "orden" integer NOT NULL,
  "longitud_maxima" integer,
  "minimo" numeric,
  "maximo" numeric,
  "precision" smallint,
  "origen_datos" text,
  "clave_comparacion" varchar(100),
  "fecha_inicio" date NOT NULL,
  "fecha_fin" date,
  PRIMARY KEY ("id"),
  CHECK (orden>=0),
  CHECK (longitud_maxima IS NULL OR longitud_maxima>0),
  CHECK (precision IS NULL OR precision>=0),
  CHECK (minimo IS NULL OR maximo IS NULL OR minimo<=maximo),
  CHECK (fecha_fin IS NULL OR fecha_fin>=fecha_inicio)
);

CREATE TABLE "field_options" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "campo_id" varchar(36) NOT NULL,
  "valor" text NOT NULL,
  "orden" integer NOT NULL,
  "fecha_inicio" date NOT NULL,
  "fecha_fin" date,
  PRIMARY KEY ("id"),
  CHECK (orden>=0),
  CHECK (fecha_fin IS NULL OR fecha_fin>=fecha_inicio)
);

CREATE TABLE "evidence_types" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "nombre" varchar(120) NOT NULL,
  "descripcion" text NOT NULL DEFAULT '',
  "estado" varchar(20) NOT NULL DEFAULT 'ACTIVO',
  PRIMARY KEY ("id")
);

CREATE TABLE "catalog_versions" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "periodo_id" varchar(36) NOT NULL,
  "version" integer NOT NULL,
  "publicado_en" timestamptz NOT NULL,
  "estado" varchar(20) NOT NULL,
  "contenido" jsonb NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("periodo_id","version"),
  CHECK (version>0)
);

CREATE TABLE "documents" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "docente_id" varchar(36) NOT NULL,
  "periodo_id" varchar(36) NOT NULL,
  "tipo" varchar(20) NOT NULL,
  "fecha_creacion" timestamptz NOT NULL DEFAULT now(),
  "ultima_modificacion" timestamptz NOT NULL DEFAULT now(),
  "fecha_envio" timestamptz,
  "fecha_aprobacion" timestamptz,
  "estado" varchar(20) NOT NULL DEFAULT 'BORRADOR',
  PRIMARY KEY ("id"),
  UNIQUE ("docente_id","periodo_id","tipo"),
  CHECK (tipo IN ('PLAN','INFORME')),
  CHECK (estado IN ('BORRADOR','ENVIADO','DEVUELTO','APROBADO')),
  CHECK (ultima_modificacion>=fecha_creacion)
);

CREATE TABLE "catalog_snapshots" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "documento_id" varchar(36) NOT NULL,
  "catalogo_version_id" varchar(36) NOT NULL,
  "version" integer NOT NULL,
  "publicado_en" timestamptz NOT NULL,
  "obligatorio" boolean NOT NULL,
  "contenido" jsonb NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("documento_id"),
  CHECK (version>0)
);

CREATE TABLE "document_versions" (
  "documento_id" varchar(36) NOT NULL,
  "numero" integer NOT NULL,
  "fecha_envio" timestamptz NOT NULL,
  "contenido_congelado" jsonb NOT NULL,
  PRIMARY KEY ("documento_id","numero"),
  CHECK (numero>0)
);

CREATE TABLE "document_sections" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "documento_id" varchar(36) NOT NULL,
  "rubro_id" varchar(36) NOT NULL,
  "estado" varchar(20) NOT NULL DEFAULT 'PENDIENTE',
  "confirmada_en" timestamptz,
  PRIMARY KEY ("id"),
  UNIQUE ("documento_id","rubro_id")
);

CREATE TABLE "projects" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "clave" varchar(80) NOT NULL,
  "nombre" varchar(250) NOT NULL,
  "financiamiento" text NOT NULL,
  "fecha_inicio" date NOT NULL,
  "fecha_fin" date,
  PRIMARY KEY ("id"),
  UNIQUE ("clave"),
  CHECK (fecha_fin IS NULL OR fecha_fin>=fecha_inicio)
);

CREATE TABLE "activity_records" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "seccion_id" varchar(36) NOT NULL,
  "actividad_id" varchar(36) NOT NULL,
  "proyecto_id" varchar(36),
  "origen_id" varchar(36),
  "fecha_captura" timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY ("id"),
  CHECK (origen_id IS NULL OR origen_id<>id)
);

CREATE TABLE "field_values" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "registro_id" varchar(36) NOT NULL,
  "campo_id" varchar(36) NOT NULL,
  "valor" jsonb NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("registro_id","campo_id")
);

CREATE TABLE "evidence" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "registro_id" varchar(36) NOT NULL,
  "tipo_id" varchar(36) NOT NULL,
  "nombre_archivo" varchar(255) NOT NULL,
  "tipo_mime" varchar(120) NOT NULL,
  "tamano_bytes" bigint NOT NULL,
  "ruta" text NOT NULL,
  "fecha_carga" timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY ("id"),
  CHECK (tamano_bytes>0)
);

CREATE TABLE "reviews" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "documento_id" varchar(36) NOT NULL,
  "version_numero" integer NOT NULL,
  "asignacion_rol_id" varchar(36) NOT NULL,
  "fecha" timestamptz NOT NULL DEFAULT now(),
  "resultado" varchar(30) NOT NULL,
  "comentario_general" text NOT NULL DEFAULT '',
  PRIMARY KEY ("id"),
  CHECK (resultado IN ('APROBADO','DEVUELTO'))
);

CREATE TABLE "observations" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "revision_id" varchar(36) NOT NULL,
  "registro_id" varchar(36) NOT NULL,
  "texto" text NOT NULL,
  "fecha" timestamptz NOT NULL DEFAULT now(),
  "atendida" boolean NOT NULL DEFAULT false,
  PRIMARY KEY ("id")
);

CREATE TABLE "work_plans" (
  "documento_id" varchar(36) NOT NULL,
  "revision" integer NOT NULL DEFAULT 1,
  "observaciones" text NOT NULL DEFAULT '',
  PRIMARY KEY ("documento_id"),
  CHECK (revision>0)
);

CREATE TABLE "activity_reports" (
  "documento_id" varchar(36) NOT NULL,
  "plan_documento_id" varchar(36) NOT NULL,
  "plan_version_numero" integer NOT NULL,
  "seccion_actual" varchar(80),
  PRIMARY KEY ("documento_id"),
  UNIQUE ("plan_documento_id")
);

CREATE TABLE "course_results" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "informe_id" varchar(36) NOT NULL,
  "asignacion_id" varchar(36) NOT NULL,
  "alumnos_aprobados" integer NOT NULL,
  "justificacion" text NOT NULL DEFAULT '',
  "inscritos_snapshot" integer NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("informe_id","asignacion_id"),
  CHECK (alumnos_aprobados>=0),
  CHECK (inscritos_snapshot>=0),
  CHECK (alumnos_aprobados<=inscritos_snapshot)
);

CREATE TABLE "registered_queries" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "validada_por_id" varchar(36) NOT NULL,
  "nombre_vista" varchar(200) NOT NULL,
  "fecha_validacion" timestamptz NOT NULL,
  PRIMARY KEY ("id")
);

CREATE TABLE "indicators" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "consulta_id" varchar(36) NOT NULL,
  "clave" varchar(80) NOT NULL,
  "nombre" varchar(200) NOT NULL,
  "descripcion" text NOT NULL DEFAULT '',
  "unidad" varchar(80) NOT NULL,
  "tipo_resultado" varchar(80) NOT NULL,
  "confidencialidad" varchar(80) NOT NULL,
  "activo" boolean NOT NULL DEFAULT true,
  PRIMARY KEY ("id"),
  UNIQUE ("clave")
);

CREATE TABLE "panels" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "propietario_id" varchar(36) NOT NULL,
  "nombre" varchar(200) NOT NULL,
  "ambito" varchar(80) NOT NULL,
  "predeterminado" boolean NOT NULL DEFAULT false,
  PRIMARY KEY ("id")
);

CREATE TABLE "career_campuses" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "carrera_id" varchar(36) NOT NULL,
  "campus_id" varchar(36) NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("carrera_id","campus_id")
);

CREATE TABLE "role_permissions" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "rol_id" varchar(36) NOT NULL,
  "permiso_id" varchar(36) NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("rol_id","permiso_id")
);

CREATE TABLE "activity_evidence_types" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "actividad_id" varchar(36) NOT NULL,
  "tipo_evidencia_id" varchar(36) NOT NULL,
  "obligatorio" boolean NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("actividad_id","tipo_evidencia_id")
);

CREATE TABLE "selected_options" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "valor_id" varchar(36) NOT NULL,
  "opcion_id" varchar(36) NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("valor_id","opcion_id")
);

CREATE TABLE "panel_indicators" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "panel_id" varchar(36) NOT NULL,
  "indicador_id" varchar(36) NOT NULL,
  "orden" integer NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("panel_id","indicador_id"),
  CHECK (orden>=0)
);

CREATE TABLE "panel_roles" (
  "id" varchar(36) NOT NULL DEFAULT chen_uuid7(),
  "panel_id" varchar(36) NOT NULL,
  "rol_id" varchar(36) NOT NULL,
  PRIMARY KEY ("id"),
  UNIQUE ("panel_id","rol_id")
);

CREATE TABLE "query_parameters" (
  "consulta_id" varchar(36) NOT NULL,
  "nombre" varchar(120) NOT NULL,
  "posicion" integer NOT NULL DEFAULT 0,
  "valor" jsonb NOT NULL,
  PRIMARY KEY ("consulta_id","nombre","posicion"),
  CHECK (posicion>=0)
);

ALTER TABLE "role_assignments" ADD CONSTRAINT "chen_fk_role_assignments_campus_id" FOREIGN KEY ("campus_id") REFERENCES "campuses"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_role_assignments_campus_id" ON "role_assignments"("campus_id");

ALTER TABLE "role_assignments" ADD CONSTRAINT "chen_fk_role_assignments_carrera_id" FOREIGN KEY ("carrera_id") REFERENCES "careers"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_role_assignments_carrera_id" ON "role_assignments"("carrera_id");

ALTER TABLE "campuses" ADD CONSTRAINT "chen_fk_campuses_universidad_id" FOREIGN KEY ("universidad_id") REFERENCES "universities"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_campuses_universidad_id" ON "campuses"("universidad_id");

ALTER TABLE "careers" ADD CONSTRAINT "chen_fk_careers_anterior_id" FOREIGN KEY ("anterior_id") REFERENCES "careers"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_careers_anterior_id" ON "careers"("anterior_id");

ALTER TABLE "study_plans" ADD CONSTRAINT "chen_fk_study_plans_carrera_id" FOREIGN KEY ("carrera_id") REFERENCES "careers"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_study_plans_carrera_id" ON "study_plans"("carrera_id");

ALTER TABLE "study_plans" ADD CONSTRAINT "chen_fk_study_plans_registrado_por_id" FOREIGN KEY ("registrado_por_id") REFERENCES "users"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_study_plans_registrado_por_id" ON "study_plans"("registrado_por_id");

ALTER TABLE "curriculum_semesters" ADD CONSTRAINT "chen_fk_curriculum_semesters_plan_id" FOREIGN KEY ("plan_id") REFERENCES "study_plans"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_curriculum_semesters_plan_id" ON "curriculum_semesters"("plan_id");

ALTER TABLE "curriculum_subjects" ADD CONSTRAINT "chen_fk_curriculum_subjects_semestre_id" FOREIGN KEY ("semestre_id") REFERENCES "curriculum_semesters"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_curriculum_subjects_semestre_id" ON "curriculum_subjects"("semestre_id");

ALTER TABLE "curriculum_subjects" ADD CONSTRAINT "chen_fk_curriculum_subjects_materia_id" FOREIGN KEY ("materia_id") REFERENCES "subjects"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_curriculum_subjects_materia_id" ON "curriculum_subjects"("materia_id");

ALTER TABLE "groups" ADD CONSTRAINT "chen_fk_groups_campus_id" FOREIGN KEY ("campus_id") REFERENCES "campuses"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_groups_campus_id" ON "groups"("campus_id");

ALTER TABLE "groups" ADD CONSTRAINT "chen_fk_groups_semestre_id" FOREIGN KEY ("semestre_id") REFERENCES "curriculum_semesters"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_groups_semestre_id" ON "groups"("semestre_id");

ALTER TABLE "groups" ADD CONSTRAINT "chen_fk_groups_periodo_id" FOREIGN KEY ("periodo_id") REFERENCES "periods"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_groups_periodo_id" ON "groups"("periodo_id");

ALTER TABLE "capture_windows" ADD CONSTRAINT "chen_fk_capture_windows_periodo_id" FOREIGN KEY ("periodo_id") REFERENCES "periods"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_capture_windows_periodo_id" ON "capture_windows"("periodo_id");

ALTER TABLE "teachers" ADD CONSTRAINT "chen_fk_teachers_usuario_id" FOREIGN KEY ("usuario_id") REFERENCES "users"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_teachers_usuario_id" ON "teachers"("usuario_id");

ALTER TABLE "teachers" ADD CONSTRAINT "chen_fk_teachers_categoria_id" FOREIGN KEY ("categoria_id") REFERENCES "teacher_categories"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_teachers_categoria_id" ON "teachers"("categoria_id");

ALTER TABLE "degrees" ADD CONSTRAINT "chen_fk_degrees_usuario_id" FOREIGN KEY ("usuario_id") REFERENCES "users"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_degrees_usuario_id" ON "degrees"("usuario_id");

ALTER TABLE "distinctions" ADD CONSTRAINT "chen_fk_distinctions_docente_id" FOREIGN KEY ("docente_id") REFERENCES "teachers"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_distinctions_docente_id" ON "distinctions"("docente_id");

ALTER TABLE "affiliations" ADD CONSTRAINT "chen_fk_affiliations_docente_id" FOREIGN KEY ("docente_id") REFERENCES "teachers"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_affiliations_docente_id" ON "affiliations"("docente_id");

ALTER TABLE "affiliations" ADD CONSTRAINT "chen_fk_affiliations_carrera_id" FOREIGN KEY ("carrera_id") REFERENCES "careers"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_affiliations_carrera_id" ON "affiliations"("carrera_id");

ALTER TABLE "teaching_assignments" ADD CONSTRAINT "chen_fk_teaching_assignments_docente_id" FOREIGN KEY ("docente_id") REFERENCES "teachers"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_teaching_assignments_docente_id" ON "teaching_assignments"("docente_id");

ALTER TABLE "teaching_assignments" ADD CONSTRAINT "chen_fk_teaching_assignments_materia_id" FOREIGN KEY ("materia_id") REFERENCES "subjects"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_teaching_assignments_materia_id" ON "teaching_assignments"("materia_id");

ALTER TABLE "teaching_assignments" ADD CONSTRAINT "chen_fk_teaching_assignments_grupo_id" FOREIGN KEY ("grupo_id") REFERENCES "groups"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_teaching_assignments_grupo_id" ON "teaching_assignments"("grupo_id");

ALTER TABLE "teaching_assignments" ADD CONSTRAINT "chen_fk_teaching_assignments_periodo_id" FOREIGN KEY ("periodo_id") REFERENCES "periods"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_teaching_assignments_periodo_id" ON "teaching_assignments"("periodo_id");

ALTER TABLE "teaching_assignments" ADD CONSTRAINT "chen_fk_teaching_assignments_anterior_id" FOREIGN KEY ("anterior_id") REFERENCES "teaching_assignments"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_teaching_assignments_anterior_id" ON "teaching_assignments"("anterior_id");

ALTER TABLE "sessions" ADD CONSTRAINT "chen_fk_sessions_session_key" FOREIGN KEY ("session_key") REFERENCES "django_session"("session_key") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_sessions_session_key" ON "sessions"("session_key");

ALTER TABLE "sessions" ADD CONSTRAINT "chen_fk_sessions_usuario_id" FOREIGN KEY ("usuario_id") REFERENCES "users"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_sessions_usuario_id" ON "sessions"("usuario_id");

ALTER TABLE "sessions" ADD CONSTRAINT "chen_fk_sessions_asignacion_rol_id" FOREIGN KEY ("asignacion_rol_id") REFERENCES "role_assignments"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_sessions_asignacion_rol_id" ON "sessions"("asignacion_rol_id");

ALTER TABLE "audit_events" ADD CONSTRAINT "chen_fk_audit_events_usuario_id" FOREIGN KEY ("usuario_id") REFERENCES "users"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_audit_events_usuario_id" ON "audit_events"("usuario_id");

ALTER TABLE "notifications" ADD CONSTRAINT "chen_fk_notifications_usuario_id" FOREIGN KEY ("usuario_id") REFERENCES "users"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_notifications_usuario_id" ON "notifications"("usuario_id");

ALTER TABLE "activity_classifications" ADD CONSTRAINT "chen_fk_activity_classifications_actividad_id" FOREIGN KEY ("actividad_id") REFERENCES "activities"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_classifications_actividad_id" ON "activity_classifications"("actividad_id");

ALTER TABLE "activity_classifications" ADD CONSTRAINT "chen_fk_activity_classifications_rubro_id" FOREIGN KEY ("rubro_id") REFERENCES "rubrics"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_classifications_rubro_id" ON "activity_classifications"("rubro_id");

ALTER TABLE "rubric_configuration" ADD CONSTRAINT "chen_fk_rubric_configuration_periodo_id" FOREIGN KEY ("periodo_id") REFERENCES "periods"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_rubric_configuration_periodo_id" ON "rubric_configuration"("periodo_id");

ALTER TABLE "rubric_configuration" ADD CONSTRAINT "chen_fk_rubric_configuration_rubro_id" FOREIGN KEY ("rubro_id") REFERENCES "rubrics"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_rubric_configuration_rubro_id" ON "rubric_configuration"("rubro_id");

ALTER TABLE "activity_configuration" ADD CONSTRAINT "chen_fk_activity_configuration_periodo_id" FOREIGN KEY ("periodo_id") REFERENCES "periods"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_configuration_periodo_id" ON "activity_configuration"("periodo_id");

ALTER TABLE "activity_configuration" ADD CONSTRAINT "chen_fk_activity_configuration_actividad_id" FOREIGN KEY ("actividad_id") REFERENCES "activities"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_configuration_actividad_id" ON "activity_configuration"("actividad_id");

ALTER TABLE "field_definitions" ADD CONSTRAINT "chen_fk_field_definitions_actividad_id" FOREIGN KEY ("actividad_id") REFERENCES "activities"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_field_definitions_actividad_id" ON "field_definitions"("actividad_id");

ALTER TABLE "field_options" ADD CONSTRAINT "chen_fk_field_options_campo_id" FOREIGN KEY ("campo_id") REFERENCES "field_definitions"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_field_options_campo_id" ON "field_options"("campo_id");

ALTER TABLE "catalog_versions" ADD CONSTRAINT "chen_fk_catalog_versions_periodo_id" FOREIGN KEY ("periodo_id") REFERENCES "periods"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_catalog_versions_periodo_id" ON "catalog_versions"("periodo_id");

ALTER TABLE "documents" ADD CONSTRAINT "chen_fk_documents_docente_id" FOREIGN KEY ("docente_id") REFERENCES "teachers"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_documents_docente_id" ON "documents"("docente_id");

ALTER TABLE "documents" ADD CONSTRAINT "chen_fk_documents_periodo_id" FOREIGN KEY ("periodo_id") REFERENCES "periods"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_documents_periodo_id" ON "documents"("periodo_id");

ALTER TABLE "catalog_snapshots" ADD CONSTRAINT "chen_fk_catalog_snapshots_documento_id" FOREIGN KEY ("documento_id") REFERENCES "documents"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_catalog_snapshots_documento_id" ON "catalog_snapshots"("documento_id");

ALTER TABLE "catalog_snapshots" ADD CONSTRAINT "chen_fk_catalog_snapshots_catalogo_version_id" FOREIGN KEY ("catalogo_version_id") REFERENCES "catalog_versions"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_catalog_snapshots_catalogo_version_id" ON "catalog_snapshots"("catalogo_version_id");

ALTER TABLE "document_versions" ADD CONSTRAINT "chen_fk_document_versions_documento_id" FOREIGN KEY ("documento_id") REFERENCES "documents"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_document_versions_documento_id" ON "document_versions"("documento_id");

ALTER TABLE "document_sections" ADD CONSTRAINT "chen_fk_document_sections_documento_id" FOREIGN KEY ("documento_id") REFERENCES "documents"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_document_sections_documento_id" ON "document_sections"("documento_id");

ALTER TABLE "document_sections" ADD CONSTRAINT "chen_fk_document_sections_rubro_id" FOREIGN KEY ("rubro_id") REFERENCES "rubrics"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_document_sections_rubro_id" ON "document_sections"("rubro_id");

ALTER TABLE "activity_records" ADD CONSTRAINT "chen_fk_activity_records_seccion_id" FOREIGN KEY ("seccion_id") REFERENCES "document_sections"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_records_seccion_id" ON "activity_records"("seccion_id");

ALTER TABLE "activity_records" ADD CONSTRAINT "chen_fk_activity_records_actividad_id" FOREIGN KEY ("actividad_id") REFERENCES "activities"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_records_actividad_id" ON "activity_records"("actividad_id");

ALTER TABLE "activity_records" ADD CONSTRAINT "chen_fk_activity_records_proyecto_id" FOREIGN KEY ("proyecto_id") REFERENCES "projects"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_records_proyecto_id" ON "activity_records"("proyecto_id");

ALTER TABLE "activity_records" ADD CONSTRAINT "chen_fk_activity_records_origen_id" FOREIGN KEY ("origen_id") REFERENCES "activity_records"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_records_origen_id" ON "activity_records"("origen_id");

ALTER TABLE "field_values" ADD CONSTRAINT "chen_fk_field_values_registro_id" FOREIGN KEY ("registro_id") REFERENCES "activity_records"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_field_values_registro_id" ON "field_values"("registro_id");

ALTER TABLE "field_values" ADD CONSTRAINT "chen_fk_field_values_campo_id" FOREIGN KEY ("campo_id") REFERENCES "field_definitions"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_field_values_campo_id" ON "field_values"("campo_id");

ALTER TABLE "evidence" ADD CONSTRAINT "chen_fk_evidence_registro_id" FOREIGN KEY ("registro_id") REFERENCES "activity_records"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_evidence_registro_id" ON "evidence"("registro_id");

ALTER TABLE "evidence" ADD CONSTRAINT "chen_fk_evidence_tipo_id" FOREIGN KEY ("tipo_id") REFERENCES "evidence_types"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_evidence_tipo_id" ON "evidence"("tipo_id");

ALTER TABLE "reviews" ADD CONSTRAINT "chen_fk_reviews_documento_id" FOREIGN KEY ("documento_id") REFERENCES "documents"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_reviews_documento_id" ON "reviews"("documento_id");

ALTER TABLE "reviews" ADD CONSTRAINT "chen_fk_reviews_asignacion_rol_id" FOREIGN KEY ("asignacion_rol_id") REFERENCES "role_assignments"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_reviews_asignacion_rol_id" ON "reviews"("asignacion_rol_id");

ALTER TABLE "observations" ADD CONSTRAINT "chen_fk_observations_revision_id" FOREIGN KEY ("revision_id") REFERENCES "reviews"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_observations_revision_id" ON "observations"("revision_id");

ALTER TABLE "observations" ADD CONSTRAINT "chen_fk_observations_registro_id" FOREIGN KEY ("registro_id") REFERENCES "activity_records"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_observations_registro_id" ON "observations"("registro_id");

ALTER TABLE "work_plans" ADD CONSTRAINT "chen_fk_work_plans_documento_id" FOREIGN KEY ("documento_id") REFERENCES "documents"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_work_plans_documento_id" ON "work_plans"("documento_id");

ALTER TABLE "activity_reports" ADD CONSTRAINT "chen_fk_activity_reports_documento_id" FOREIGN KEY ("documento_id") REFERENCES "documents"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_reports_documento_id" ON "activity_reports"("documento_id");

ALTER TABLE "activity_reports" ADD CONSTRAINT "chen_fk_activity_reports_plan_documento_id" FOREIGN KEY ("plan_documento_id") REFERENCES "work_plans"("documento_id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_reports_plan_documento_id" ON "activity_reports"("plan_documento_id");

ALTER TABLE "course_results" ADD CONSTRAINT "chen_fk_course_results_informe_id" FOREIGN KEY ("informe_id") REFERENCES "activity_reports"("documento_id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_course_results_informe_id" ON "course_results"("informe_id");

ALTER TABLE "course_results" ADD CONSTRAINT "chen_fk_course_results_asignacion_id" FOREIGN KEY ("asignacion_id") REFERENCES "teaching_assignments"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_course_results_asignacion_id" ON "course_results"("asignacion_id");

ALTER TABLE "registered_queries" ADD CONSTRAINT "chen_fk_registered_queries_validada_por_id" FOREIGN KEY ("validada_por_id") REFERENCES "users"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_registered_queries_validada_por_id" ON "registered_queries"("validada_por_id");

ALTER TABLE "indicators" ADD CONSTRAINT "chen_fk_indicators_consulta_id" FOREIGN KEY ("consulta_id") REFERENCES "registered_queries"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_indicators_consulta_id" ON "indicators"("consulta_id");

ALTER TABLE "panels" ADD CONSTRAINT "chen_fk_panels_propietario_id" FOREIGN KEY ("propietario_id") REFERENCES "users"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_panels_propietario_id" ON "panels"("propietario_id");

ALTER TABLE "career_campuses" ADD CONSTRAINT "chen_fk_career_campuses_carrera_id" FOREIGN KEY ("carrera_id") REFERENCES "careers"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_career_campuses_carrera_id" ON "career_campuses"("carrera_id");

ALTER TABLE "career_campuses" ADD CONSTRAINT "chen_fk_career_campuses_campus_id" FOREIGN KEY ("campus_id") REFERENCES "campuses"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_career_campuses_campus_id" ON "career_campuses"("campus_id");

ALTER TABLE "role_permissions" ADD CONSTRAINT "chen_fk_role_permissions_rol_id" FOREIGN KEY ("rol_id") REFERENCES "roles"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_role_permissions_rol_id" ON "role_permissions"("rol_id");

ALTER TABLE "role_permissions" ADD CONSTRAINT "chen_fk_role_permissions_permiso_id" FOREIGN KEY ("permiso_id") REFERENCES "permissions"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_role_permissions_permiso_id" ON "role_permissions"("permiso_id");

ALTER TABLE "activity_evidence_types" ADD CONSTRAINT "chen_fk_activity_evidence_types_actividad_id" FOREIGN KEY ("actividad_id") REFERENCES "activities"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_evidence_types_actividad_id" ON "activity_evidence_types"("actividad_id");

ALTER TABLE "activity_evidence_types" ADD CONSTRAINT "chen_fk_activity_evidence_types_tipo_evidencia_id" FOREIGN KEY ("tipo_evidencia_id") REFERENCES "evidence_types"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_activity_evidence_types_tipo_evidencia_id" ON "activity_evidence_types"("tipo_evidencia_id");

ALTER TABLE "selected_options" ADD CONSTRAINT "chen_fk_selected_options_valor_id" FOREIGN KEY ("valor_id") REFERENCES "field_values"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_selected_options_valor_id" ON "selected_options"("valor_id");

ALTER TABLE "selected_options" ADD CONSTRAINT "chen_fk_selected_options_opcion_id" FOREIGN KEY ("opcion_id") REFERENCES "field_options"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_selected_options_opcion_id" ON "selected_options"("opcion_id");

ALTER TABLE "panel_indicators" ADD CONSTRAINT "chen_fk_panel_indicators_panel_id" FOREIGN KEY ("panel_id") REFERENCES "panels"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_panel_indicators_panel_id" ON "panel_indicators"("panel_id");

ALTER TABLE "panel_indicators" ADD CONSTRAINT "chen_fk_panel_indicators_indicador_id" FOREIGN KEY ("indicador_id") REFERENCES "indicators"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_panel_indicators_indicador_id" ON "panel_indicators"("indicador_id");

ALTER TABLE "panel_roles" ADD CONSTRAINT "chen_fk_panel_roles_panel_id" FOREIGN KEY ("panel_id") REFERENCES "panels"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_panel_roles_panel_id" ON "panel_roles"("panel_id");

ALTER TABLE "panel_roles" ADD CONSTRAINT "chen_fk_panel_roles_rol_id" FOREIGN KEY ("rol_id") REFERENCES "roles"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_panel_roles_rol_id" ON "panel_roles"("rol_id");

ALTER TABLE "query_parameters" ADD CONSTRAINT "chen_fk_query_parameters_consulta_id" FOREIGN KEY ("consulta_id") REFERENCES "registered_queries"("id") ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED;

CREATE INDEX "chen_idx_query_parameters_consulta_id" ON "query_parameters"("consulta_id");

ALTER TABLE roles ADD COLUMN descripcion text NOT NULL DEFAULT '', ADD COLUMN es_unico boolean NOT NULL DEFAULT false;

ALTER TABLE role_assignments ADD COLUMN numero_oficio text, ADD COLUMN alcance varchar(20) GENERATED ALWAYS AS (CASE WHEN carrera_id IS NOT NULL THEN 'CARRERA' WHEN campus_id IS NOT NULL THEN 'CAMPUS' ELSE 'INSTITUCIONAL' END) STORED, ADD CONSTRAINT chen_vigencia_rol CHECK(fin IS NULL OR fin>=inicio);

ALTER TABLE periods ADD COLUMN anio_inicio smallint GENERATED ALWAYS AS (extract(year FROM inicio)::smallint) STORED, ADD COLUMN ciclo varchar(20);

ALTER TABLE role_assignments ADD CONSTRAINT chen_rol_carrera_campus FOREIGN KEY(carrera_id,campus_id) REFERENCES career_campuses(carrera_id,campus_id) DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE reviews ADD CONSTRAINT chen_revision_version FOREIGN KEY(documento_id,version_numero) REFERENCES document_versions(documento_id,numero) DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE activity_reports ADD CONSTRAINT chen_informe_version_plan FOREIGN KEY(plan_documento_id,plan_version_numero) REFERENCES document_versions(documento_id,numero) DEFERRABLE INITIALLY DEFERRED;
