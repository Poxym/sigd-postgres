CREATE UNIQUE INDEX chen_grado_maximo ON degrees(usuario_id) WHERE es_maximo;

-- Rol marcado único: no se permiten dos nombramientos simultáneos en el mismo alcance.
CREATE OR REPLACE FUNCTION chen_unique_role() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE a record; conflicts boolean;
BEGIN
 FOR a IN SELECT ra.* FROM role_assignments ra JOIN roles r ON r.id=ra.rol_id
  WHERE r.es_unico AND r.activo AND (CASE WHEN TG_TABLE_NAME='roles' THEN ra.rol_id=NEW.id ELSE ra.id=NEW.id END)
 LOOP
  PERFORM pg_advisory_xact_lock(hashtextextended(a.rol_id||coalesce(a.campus_id,'')||coalesce(a.carrera_id,''),0));
  SELECT EXISTS(SELECT 1 FROM role_assignments b WHERE b.id<>a.id AND b.rol_id=a.rol_id
   AND b.campus_id IS NOT DISTINCT FROM a.campus_id AND b.carrera_id IS NOT DISTINCT FROM a.carrera_id
   AND daterange(a.inicio,a.fin,'[]') && daterange(b.inicio,b.fin,'[]')) INTO conflicts;
  IF conflicts THEN RAISE EXCEPTION 'Rol único con nombramientos que se traslapan' USING ERRCODE='23514'; END IF;
 END LOOP;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER chen_single_assignment AFTER INSERT OR UPDATE ON role_assignments DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_unique_role();
CREATE CONSTRAINT TRIGGER chen_single_role AFTER UPDATE ON roles DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_unique_role();

CREATE OR REPLACE FUNCTION chen_doc_state() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE d record;
BEGIN
 SELECT * INTO d FROM documents WHERE id=NEW.id;
 IF NOT FOUND THEN RETURN NULL; END IF;
 IF d.estado IN ('ENVIADO','APROBADO','DEVUELTO') AND NOT EXISTS(SELECT 1 FROM document_versions WHERE documento_id=d.id) THEN
  RAISE EXCEPTION 'Estado de documento exige una versión congelada' USING ERRCODE='23514';
 END IF;
 IF d.estado='APROBADO' AND NOT EXISTS(SELECT 1 FROM reviews WHERE documento_id=d.id AND resultado='APROBADO') THEN
  RAISE EXCEPTION 'Documento aprobado exige revisión aprobatoria' USING ERRCODE='23514';
 END IF;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER chen_doc_state AFTER INSERT OR UPDATE ON documents DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_doc_state();

CREATE OR REPLACE FUNCTION chen_no_cycle() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE bad boolean;
BEGIN
 EXECUTE format('WITH RECURSIVE chain(id,parent) AS (SELECT id,%1$I FROM %2$I WHERE id=$1 UNION SELECT t.id,t.%1$I FROM %2$I t JOIN chain c ON t.id=c.parent) SELECT EXISTS(SELECT 1 FROM chain WHERE parent=$1)',TG_ARGV[0],TG_TABLE_NAME) INTO bad USING NEW.id;
 IF bad THEN RAISE EXCEPTION 'Ciclo en %',TG_TABLE_NAME USING ERRCODE='23514'; END IF;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER chen_career_cycle AFTER INSERT OR UPDATE ON careers DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_no_cycle('anterior_id');
CREATE CONSTRAINT TRIGGER chen_assignment_cycle AFTER INSERT OR UPDATE ON teaching_assignments DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_no_cycle('anterior_id');
CREATE CONSTRAINT TRIGGER chen_record_cycle AFTER INSERT OR UPDATE ON activity_records DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION chen_no_cycle('origen_id');
