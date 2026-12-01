-- Restricciones entre entidades y atributos derivados del Chen V2.
CREATE OR REPLACE FUNCTION chen_document_shape() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE did varchar(36); d record; np int; ni int; ns int;
BEGIN
 IF TG_TABLE_NAME='documents' THEN did:=coalesce(NEW.id,OLD.id); ELSE did:=coalesce(NEW.documento_id,OLD.documento_id); END IF;
 SELECT * INTO d FROM documents WHERE id=did;
 IF NOT FOUND THEN RETURN NULL; END IF;
 SELECT count(*) INTO np FROM work_plans WHERE documento_id=did;
 SELECT count(*) INTO ni FROM activity_reports WHERE documento_id=did;
 SELECT count(*) INTO ns FROM catalog_snapshots WHERE documento_id=did;
 IF ns<>1 OR (d.tipo='PLAN' AND (np<>1 OR ni<>0)) OR (d.tipo='INFORME' AND (ni<>1 OR np<>0)) THEN
  RAISE EXCEPTION 'Documento %: requiere un snapshot y su especialización única %',did,d.tipo USING ERRCODE='23514';
 END IF;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER chen_shape_document AFTER INSERT OR UPDATE ON documents DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_document_shape();
CREATE CONSTRAINT TRIGGER chen_shape_plan AFTER INSERT OR UPDATE OR DELETE ON work_plans DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_document_shape();
CREATE CONSTRAINT TRIGGER chen_shape_report AFTER INSERT OR UPDATE OR DELETE ON activity_reports DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_document_shape();
CREATE CONSTRAINT TRIGGER chen_shape_snapshot AFTER INSERT OR UPDATE OR DELETE ON catalog_snapshots DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_document_shape();

CREATE OR REPLACE FUNCTION chen_snapshot_source() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v record; d record;
BEGIN
 SELECT * INTO v FROM catalog_versions WHERE id=NEW.catalogo_version_id;
 SELECT * INTO d FROM documents WHERE id=NEW.documento_id;
 IF v.periodo_id<>d.periodo_id OR NEW.version<>v.version OR NEW.contenido<>v.contenido THEN
  RAISE EXCEPTION 'Snapshot ajeno al periodo o contenido/versión de origen' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER chen_snapshot_source BEFORE INSERT ON catalog_snapshots FOR EACH ROW EXECUTE FUNCTION chen_snapshot_source();

CREATE OR REPLACE FUNCTION chen_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION '% conserva historia: no admite %',TG_TABLE_NAME,TG_OP USING ERRCODE='23514'; END $$;
CREATE TRIGGER chen_frozen_versions BEFORE UPDATE OR DELETE ON document_versions FOR EACH ROW EXECUTE FUNCTION chen_immutable();
CREATE TRIGGER chen_frozen_snapshots BEFORE UPDATE OR DELETE ON catalog_snapshots FOR EACH ROW EXECUTE FUNCTION chen_immutable();
CREATE TRIGGER chen_append_audit BEFORE UPDATE OR DELETE ON audit_events FOR EACH ROW EXECUTE FUNCTION chen_immutable();

CREATE OR REPLACE FUNCTION chen_catalog_frozen() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.estado='PUBLICADO' OR EXISTS(SELECT 1 FROM catalog_snapshots WHERE catalogo_version_id=OLD.id) THEN
  IF TG_OP='DELETE' THEN RAISE EXCEPTION 'Catálogo publicado/referenciado: no se elimina' USING ERRCODE='23514'; END IF;
  IF (OLD.periodo_id,OLD.version,OLD.publicado_en,OLD.contenido) IS DISTINCT FROM (NEW.periodo_id,NEW.version,NEW.publicado_en,NEW.contenido) THEN
   RAISE EXCEPTION 'Contenido de catálogo publicado/referenciado es inmutable' USING ERRCODE='23514';
  END IF;
 END IF;
 RETURN CASE WHEN TG_OP='DELETE' THEN OLD ELSE NEW END;
END $$;
CREATE TRIGGER chen_catalog_history BEFORE UPDATE OR DELETE ON catalog_versions FOR EACH ROW EXECUTE FUNCTION chen_catalog_frozen();

CREATE OR REPLACE FUNCTION chen_review_integrity() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE own varchar(36); a record;
BEGIN
 SELECT t.usuario_id INTO own FROM documents d JOIN teachers t ON t.id=d.docente_id WHERE d.id=NEW.documento_id;
 SELECT ra.*,r.activo AS rol_activo INTO a FROM role_assignments ra JOIN roles r ON r.id=ra.rol_id WHERE ra.id=NEW.asignacion_rol_id;
 IF own=a.usuario_id THEN RAISE EXCEPTION 'No se permite autoaprobar ni autorevisar' USING ERRCODE='23514'; END IF;
 IF NOT a.rol_activo OR NEW.fecha::date<a.inicio OR (a.fin IS NOT NULL AND NEW.fecha::date>a.fin) THEN
  RAISE EXCEPTION 'Asignación de rol fuera de vigencia' USING ERRCODE='23514';
 END IF;
 IF NEW.resultado='DEVUELTO' AND length(btrim(NEW.comentario_general))=0 THEN
  RAISE EXCEPTION 'Devolución requiere comentario' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER chen_review_integrity BEFORE INSERT OR UPDATE ON reviews FOR EACH ROW EXECUTE FUNCTION chen_review_integrity();

CREATE OR REPLACE FUNCTION chen_report_integrity() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE p record; d record;
BEGIN
 SELECT * INTO p FROM documents WHERE id=NEW.plan_documento_id;
 SELECT * INTO d FROM documents WHERE id=NEW.documento_id;
 IF p.tipo<>'PLAN' OR p.estado<>'APROBADO' OR p.docente_id<>d.docente_id OR p.periodo_id<>d.periodo_id THEN
  RAISE EXCEPTION 'Informe requiere Plan aprobado del mismo docente y periodo' USING ERRCODE='23514';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM reviews WHERE documento_id=p.id AND version_numero=NEW.plan_version_numero AND resultado='APROBADO') THEN
  RAISE EXCEPTION 'La versión exacta del Plan no está aprobada' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER chen_report_integrity BEFORE INSERT OR UPDATE ON activity_reports FOR EACH ROW EXECUTE FUNCTION chen_report_integrity();

CREATE OR REPLACE FUNCTION chen_course_snapshot() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE a record; d record; g record;
BEGIN
 SELECT * INTO a FROM teaching_assignments WHERE id=NEW.asignacion_id;
 SELECT doc.* INTO d FROM activity_reports r JOIN documents doc ON doc.id=r.documento_id WHERE r.documento_id=NEW.informe_id;
 SELECT * INTO g FROM groups WHERE id=a.grupo_id;
 IF a.docente_id<>d.docente_id OR a.periodo_id<>d.periodo_id OR g.periodo_id<>a.periodo_id THEN
  RAISE EXCEPTION 'Curso ajeno al docente/periodo del Informe' USING ERRCODE='23514';
 END IF;
 IF TG_OP='INSERT' THEN NEW.inscritos_snapshot:=a.alumnos_inscritos;
 ELSIF (NEW.asignacion_id,NEW.inscritos_snapshot) IS DISTINCT FROM (OLD.asignacion_id,OLD.inscritos_snapshot) THEN
  RAISE EXCEPTION 'El denominador histórico del curso no se reescribe' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER chen_course_snapshot BEFORE INSERT OR UPDATE ON course_results FOR EACH ROW EXECUTE FUNCTION chen_course_snapshot();

CREATE OR REPLACE FUNCTION chen_selected_field() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM field_values v JOIN field_options o ON o.campo_id=v.campo_id WHERE v.id=NEW.valor_id AND o.id=NEW.opcion_id) THEN
  RAISE EXCEPTION 'Opción ajena a la definición del valor' USING ERRCODE='23514';
 END IF; RETURN NEW;
END $$;
CREATE TRIGGER chen_selected_field BEFORE INSERT OR UPDATE ON selected_options FOR EACH ROW EXECUTE FUNCTION chen_selected_field();

CREATE OR REPLACE FUNCTION chen_field_activity() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM activity_records r JOIN field_definitions f ON f.actividad_id=r.actividad_id WHERE r.id=NEW.registro_id AND f.id=NEW.campo_id) THEN
  RAISE EXCEPTION 'Campo ajeno a la actividad del registro' USING ERRCODE='23514';
 END IF; RETURN NEW;
END $$;
CREATE TRIGGER chen_field_activity BEFORE INSERT OR UPDATE ON field_values FOR EACH ROW EXECUTE FUNCTION chen_field_activity();

CREATE OR REPLACE FUNCTION chen_session_owner() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.asignacion_rol_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM role_assignments WHERE id=NEW.asignacion_rol_id AND usuario_id=NEW.usuario_id) THEN
  RAISE EXCEPTION 'El rol activo debe pertenecer al usuario de la sesión' USING ERRCODE='23514';
 END IF; RETURN NEW;
END $$;
CREATE TRIGGER chen_session_owner BEFORE INSERT OR UPDATE ON sessions FOR EACH ROW EXECUTE FUNCTION chen_session_owner();

-- Los atributos derivados se consultan; no se capturan porcentajes independientes.
CREATE VIEW chen_periodos AS SELECT p.*,p.clave AS nombre,p.minutos_maximos_semana/60.0 AS horas_maximas_semana FROM periods p;
CREATE VIEW chen_asignaciones_rol AS SELECT a.*,CASE WHEN r.activo AND a.inicio<=current_date AND (a.fin IS NULL OR a.fin>=current_date) THEN 'ACTIVO' ELSE 'INACTIVO' END AS estado_vigencia FROM role_assignments a JOIN roles r ON r.id=a.rol_id;
CREATE VIEW chen_docente_carga AS SELECT t.id AS docente_id,coalesce(sum(a.horas_semana) FILTER(WHERE a.estado='ACTIVO' AND a.fecha_inicio<=current_date AND (a.fecha_fin IS NULL OR a.fecha_fin>=current_date) AND p.inicio<=current_date AND p.fin>=current_date),0) AS horas_semana FROM teachers t LEFT JOIN teaching_assignments a ON a.docente_id=t.id LEFT JOIN periods p ON p.id=a.periodo_id GROUP BY t.id;
CREATE VIEW chen_configuracion_rubro AS SELECT c.*,CASE WHEN orden_informe BETWEEN 1 AND 26 THEN chr(64+orden_informe) END AS letra FROM rubric_configuration c;
CREATE VIEW chen_plan_versiones AS SELECT p.*,coalesce(max(v.numero),0) AS version,max(v.numero) FILTER(WHERE v.fecha_envio IS NOT NULL) AS version_enviada FROM work_plans p LEFT JOIN document_versions v ON v.documento_id=p.documento_id GROUP BY p.documento_id;
CREATE VIEW chen_resultados_curso AS SELECT c.*,c.inscritos_snapshot-c.alumnos_aprobados AS reprobados,100.0*(c.inscritos_snapshot-c.alumnos_aprobados)/nullif(c.inscritos_snapshot,0) AS porcentaje_reprobacion FROM course_results c;
CREATE VIEW chen_reprobacion_informe AS SELECT r.documento_id,100.0*sum(c.inscritos_snapshot-c.alumnos_aprobados)/nullif(sum(c.inscritos_snapshot),0) AS reprobacion_global FROM activity_reports r LEFT JOIN course_results c ON c.informe_id=r.documento_id GROUP BY r.documento_id;
CREATE VIEW chen_evidencias AS SELECT e.*,tamano_bytes/1024.0 AS tamano_kib FROM evidence e;
