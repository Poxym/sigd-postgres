"""Inventario de BD y recorrido real del backend inalterado, en base CI aislada."""
import os,sys,json,re,subprocess,hashlib
from pathlib import Path
from urllib.parse import urlsplit
from decimal import Decimal
from migrate_chen import environment,source_contract,ROOT

def main():
    url,env=environment();system=source_contract()
    exercise='--exercise' in sys.argv
    dbname=urlsplit(url).path.lstrip('/')
    if exercise and (os.environ.get('SIGD_ALLOW_TEST_DATA')!='1' or not (dbname.endswith('_ci') or dbname.startswith('test_'))):
        raise RuntimeError('El recorrido con datos sintéticos solo se ejecuta con SIGD_ALLOW_TEST_DATA=1 en una base *_ci o test_*.')
    env.update({'DJANGO_ALLOWED_HOSTS':'testserver,localhost,127.0.0.1','DJANGO_DEBUG':'1','EMAIL_BACKEND':'django.core.mail.backends.locmem.EmailBackend'})
    os.environ.update(env);sys.path.insert(0,str(system/'backend'))
    import django
    django.setup()
    from django.db import connection,transaction,IntegrityError
    from django.test import Client
    from django.core import mail
    from apps.identidad.models import Usuario,Rol,AsignacionRol
    from apps.estructura.models import Periodo
    from apps.core.ids import nuevo_id
    from datetime import date,timedelta
    done=[]
    def check(name,condition):
        if not condition:raise AssertionError(name)
        done.append(name)
    def sql(query,args=(),one=False):
        with connection.cursor() as c:
            c.execute(query,args or None)
            if c.description:return c.fetchone() if one else c.fetchall()
    def insert(table,**data):
        cols=','.join('"'+x+'"' for x in data)
        return sql('INSERT INTO "'+table+'" ('+cols+') VALUES ('+','.join(['%s']*len(data))+') RETURNING '+('documento_id' if table in ['work_plans','activity_reports'] else 'id'),list(data.values()),True)[0]
    def bad(name,query,args,states):
        try:
            with transaction.atomic():
                sql(query,args);sql('SET CONSTRAINTS ALL IMMEDIATE')
        except IntegrityError as e:
            check(name,getattr(e.__cause__,'sqlstate',None) in states)
        else:raise AssertionError('La BD aceptó: '+name)
    model=json.loads((ROOT/'modelo/chen-v2/schema.json').read_text(encoding='utf8'))
    for t in model['tables']:
        cols={r[0] for r in sql('SELECT column_name FROM information_schema.columns WHERE table_schema=%s AND table_name=%s',('public',t['name']))}
        check('columnas '+t['name'],{c['name'] for c in t['columns']}<=cols)
    check('48 entidades Chen representadas',len([t for t in model['tables'] if t['entity']])==48)
    fk_count=sql("SELECT count(*) FROM information_schema.table_constraints WHERE table_schema='public' AND constraint_type='FOREIGN KEY' AND constraint_name LIKE 'chen_%'",one=True)[0]
    check('FK Chen instaladas',fk_count>60)
    if not exercise:
        print(json.dumps({'ok':True,'checks':done,'chen_foreign_keys':fk_count,'system_source_unchanged':True},ensure_ascii=False));return
    pw='Luz#2044Monte!'
    u=Usuario.objects.create_user('docente.chen@unistmo.example',pw,numero_empleado='99001',nombres='Luz',primer_apellido='Arce')
    head=Usuario.objects.create_user('jefe.chen@unistmo.example',pw,numero_empleado='99002',nombres='Mateo',primer_apellido='Vega')
    admin=Usuario.objects.create_user('admin.chen@unistmo.example',pw,numero_empleado='99003',nombres='Iris',primer_apellido='Soto')
    assignments={}
    for person,code in [(u,'DOCENTE'),(head,'JEFE_CARRERA'),(admin,'ADMINISTRADOR')]:
        rol,_=Rol.objects.get_or_create(codigo=code,defaults={'nombre':code})
        assignments[code]=AsignacionRol.objects.create(usuario=person,rol=rol,inicio=date.today()-timedelta(days=1))
    check('UUID nativo v7 y contraseña Django',u.id[14]=='7' and u.check_password(pw))
    baseline={'id':u.id,'password':u.password,'correo':u.correo}
    def client():
        c=Client(enforce_csrf_checks=True);r=c.get('/api/identidad/sesion/');check('CSRF inicial de Carlos',r.status_code==204 and 'csrftoken' in c.cookies);return c
    def post(c,path,data,method='POST'):
        return c.generic(method,path,json.dumps(data),content_type='application/json',HTTP_X_CSRFTOKEN=c.cookies['csrftoken'].value)
    c=client();r=post(c,'/api/identidad/acceso/',{'correo':u.correo,'password':pw})
    check('login nativo contra PostgreSQL',r.status_code==200 and r.json()['id']==u.id)
    check('una sola sesión: sessionid Django', 'sessionid' in c.cookies and 'sigd' not in c.cookies)
    check('perfil y módulos nativos',c.get('/api/identidad/sesion/').json()['modulos']==['plan','informe'])
    check('sesión persistida por Django',sql('SELECT count(*) FROM django_session WHERE session_key=%s',(c.cookies['sessionid'].value,),True)[0]==1)
    check('rechazo CSRF sin token',Client(enforce_csrf_checks=True).post('/api/identidad/acceso/',data='{}',content_type='application/json').status_code==403)
    check('salir por contrato de Carlos',post(c,'/api/identidad/sesion/',{},'DELETE').status_code==204 and c.get('/api/identidad/sesion/').status_code==204)
    a=client();check('login Administración',post(a,'/api/identidad/acceso/',{'correo':admin.correo,'password':pw}).status_code==200)
    r=post(a,'/api/estructura/periodos/',{'clave':'CHEN-2040','inicio':'2040-01-01','fin':'2040-06-30'})
    check('crear periodo con API sin cambiar sistema',r.status_code==201)
    period=Periodo.objects.get(id=r.json()['id'])
    check('nombre y tipos de columnas compatibles',period.clave=='CHEN-2040' and period.semanas_efectivas==14)
    Usuario.objects.create_user('activar.chen@unistmo.example',None,numero_empleado='99004',nombres='Alma',primer_apellido='Rios')
    pending=client();r=post(pending,'/api/identidad/activacion/',{'correo':'activar.chen@unistmo.example'})
    check('activación: desafío almacenado',r.status_code==200 and sql('SELECT count(*) FROM verification_challenges',one=True)[0]>0)
    code=re.search(r'\b\d{6}\b',mail.outbox[-1].body).group()
    check('activación nativa por correo',post(pending,'/api/identidad/activacion/activar/',{'desafio_id':r.json()['desafio_id'],'codigo':code,'password':pw}).status_code==204)
    r=post(pending,'/api/identidad/recuperacion/',{'correo':'activar.chen@unistmo.example'});code=re.search(r'\b\d{6}\b',mail.outbox[-1].body).group()
    npw='Otra#2045Clave!'
    check('recuperación nativa por correo',post(pending,'/api/identidad/recuperacion/restablecer/',{'desafio_id':r.json()['desafio_id'],'codigo':code,'password_nueva':npw}).status_code==204)
    check('login tras recuperar',post(pending,'/api/identidad/acceso/',{'correo':'activar.chen@unistmo.example','password':npw}).status_code==200)
    with transaction.atomic():
        uni=insert('universities',nombre='Universidad sintética Chen')
        cp1=insert('campuses',universidad_id=uni,nombre='Campus A');cp2=insert('campuses',universidad_id=uni,nombre='Campus B')
        career=insert('careers',clave='CHEN',nombre='Carrera compartida')
        insert('career_campuses',carrera_id=career,campus_id=cp1);insert('career_campuses',carrera_id=career,campus_id=cp2)
        cat=insert('teacher_categories',nombre='Categoría',nivel='A')
        teacher=insert('teachers',usuario_id=u.id,categoria_id=cat,fecha_ingreso='2026-01-01')
        insert('affiliations',docente_id=teacher,carrera_id=career,fecha_inicio='2026-01-01')
        sp=insert('study_plans',carrera_id=career,registrado_por_id=admin.id,nombre_oficial='Plan',cantidad_semestres=8,creditos_totales=300,fecha_registro='2026-01-01')
        sem=insert('curriculum_semesters',plan_id=sp,numero=1)
        sub=insert('subjects',nombre='Materia',creditos=6)
        insert('curriculum_subjects',semestre_id=sem,materia_id=sub)
        group=insert('groups',campus_id=cp1,semestre_id=sem,periodo_id=period.id,clave='A',tipo='NORMAL',cupo=40)
        assignment=insert('teaching_assignments',docente_id=teacher,materia_id=sub,grupo_id=group,periodo_id=period.id,alumnos_inscritos=30,horas_semana=6,fecha_inicio='2040-01-01')
        rubric=insert('rubrics',clave='DOC',nombre='Docencia',eje='DOCENCIA')
        activity=insert('activities',clave='CLASE',nombre='Clase')
        field=insert('field_definitions',actividad_id=activity,nombre='Título',tipo='TEXTO',obligatorio=True,orden=1,fecha_inicio='2026-01-01')
        option=insert('field_options',campo_id=field,valor='Ejemplo',orden=1,fecha_inicio='2026-01-01')
        content=json.dumps({'rubros':[{'id':rubric,'actividades':[activity]}]})
        catalog=insert('catalog_versions',periodo_id=period.id,version=1,publicado_en='2026-12-01T00:00:00Z',estado='PUBLICADO',contenido=content)
        def doc(kind):
            did=insert('documents',docente_id=teacher,periodo_id=period.id,tipo=kind)
            snap=insert('catalog_snapshots',documento_id=did,catalogo_version_id=catalog,version=1,publicado_en='2026-12-01T00:00:00Z',obligatorio=True,contenido=content)
            return did,snap
        plan,snapshot=doc('PLAN');insert('work_plans',documento_id=plan)
        sql('INSERT INTO document_versions(documento_id,numero,fecha_envio,contenido_congelado) VALUES(%s,1,now(),%s)',(plan,json.dumps({'captura':'congelada'})))
        section=insert('document_sections',documento_id=plan,rubro_id=rubric)
        record=insert('activity_records',seccion_id=section,actividad_id=activity)
        val=insert('field_values',registro_id=record,campo_id=field,valor=json.dumps('Ejemplo'))
        insert('selected_options',valor_id=val,opcion_id=option)
        insert('reviews',documento_id=plan,version_numero=1,asignacion_rol_id=assignments['JEFE_CARRERA'].id,resultado='APROBADO')
        sql("UPDATE documents SET estado='APROBADO' WHERE id=%s",(plan,))
        report,_=doc('INFORME');insert('activity_reports',documento_id=report,plan_documento_id=plan,plan_version_numero=1)
        course=insert('course_results',informe_id=report,asignacion_id=assignment,alumnos_aprobados=20)
    check('Carrera Campus realmente M:N',sql('SELECT count(*) FROM career_campuses WHERE carrera_id=%s',(career,),True)[0]==2)
    check('snapshot separado de catálogo versión',sql('SELECT catalogo_version_id FROM catalog_snapshots WHERE id=%s',(snapshot,),True)[0]==catalog)
    check('reprobados derivados y ponderados',sql('SELECT reprobados FROM chen_resultados_curso WHERE id=%s',(course,),True)[0]==10 and abs(sql('SELECT reprobacion_global FROM chen_reprobacion_informe WHERE documento_id=%s',(report,),True)[0]-Decimal('33.3333333333'))<Decimal('.001'))
    bad('clave parcial de versión es única por documento','INSERT INTO document_versions VALUES(%s,1,now(),%s)',(plan,'{}'),{'23505'})
    bad('versión congelada no se actualiza','UPDATE document_versions SET contenido_congelado=%s WHERE documento_id=%s',('{}',plan),{'23514'})
    bad('snapshot no se reescribe','UPDATE catalog_snapshots SET contenido=%s WHERE id=%s',('{}',snapshot),{'23514'})
    bad('catálogo publicado no se reescribe','UPDATE catalog_versions SET contenido=%s WHERE id=%s',('{}',catalog),{'23514'})
    bad('no autorrevisión','INSERT INTO reviews(documento_id,version_numero,asignacion_rol_id,resultado) VALUES(%s,1,%s,%s)',(plan,assignments['DOCENTE'].id,'APROBADO'),{'23514'})
    bad('no más aprobados que inscritos','UPDATE course_results SET alumnos_aprobados=31 WHERE id=%s',(course,),{'23514'})
    bad('FK sin referencia rechazada','INSERT INTO campuses(universidad_id,nombre) VALUES(%s,%s)',(nuevo_id(),'Huérfano'),{'23503'})
    bad('carrera no puede ser su propia antecesora','UPDATE careers SET anterior_id=id WHERE id=%s',(career,),{'23514'})
    bad('asignación no puede sustituirse a sí misma','UPDATE teaching_assignments SET anterior_id=id WHERE id=%s',(assignment,),{'23514'})
    bad('registro no puede originarse a sí mismo','UPDATE activity_records SET origen_id=id WHERE id=%s',(record,),{'23514'})
    unique_role=Rol.objects.create(codigo='CHEN_UNICO',nombre='Prueba de exclusividad')
    sql('UPDATE roles SET es_unico=true WHERE id=%s',(unique_role.id,))
    AsignacionRol.objects.create(usuario=head,rol=unique_role,inicio=date.today())
    bad('rol único impide nombramientos simultáneos','INSERT INTO role_assignments(id,usuario_id,rol_id,inicio) VALUES(%s,%s,%s,%s)',(nuevo_id(),admin.id,unique_role.id,date.today()),{'23514'})
    other_period=Periodo.objects.create(clave='CHEN-2042',inicio='2042-01-01',fin='2042-06-30')
    bad('documento debe tener snapshot y especialización','INSERT INTO documents(docente_id,periodo_id,tipo) VALUES(%s,%s,%s)',(teacher,other_period.id,'PLAN'),{'23514'})
    # Repetir el despliegue no reescribe contraseñas ni identidades y no altera el código.
    subprocess.run([sys.executable,str(ROOT/'tools/migrate_chen.py')],env=env,check=True)
    u.refresh_from_db();check('migración repetida preserva identidad y hash',{'id':u.id,'password':u.password,'correo':u.correo}==baseline)
    check('contrato de origen permanece intacto',source_contract()==system)
    source_fingerprints={name:hashlib.sha256((system/name).read_text(encoding='utf-8-sig').replace('\r\n','\n').encode()).hexdigest() for name in json.loads((ROOT/'modelo/chen-v2/system-contract.json').read_text())['files']}
    output={'ok':True,'system_commit':model['system']['commit'],'system_source_unchanged':True,'entities':48,'business_tables':55,'chen_foreign_keys':fk_count,'checks':done,'source_fingerprints':source_fingerprints}
    out=ROOT/'evidence';out.mkdir(exist_ok=True);(out/'verification.json').write_text(json.dumps(output,ensure_ascii=False,indent=2),encoding='utf8')
    print(json.dumps(output,ensure_ascii=False))

if __name__=='__main__':
    try:main()
    except Exception as e:print(str(e),file=sys.stderr);raise
