"""Migra únicamente PostgreSQL; el código de sigd-sistema se utiliza en solo lectura."""
import hashlib,json,os,subprocess,sys
from pathlib import Path
from urllib.parse import urlsplit,unquote,parse_qs
import psycopg

ROOT=Path(__file__).resolve().parents[1]
def environment():
    raw=os.environ.get('DATABASE_URL')
    if not raw:raise RuntimeError('Define DATABASE_URL hacia la misma base usada por el sistema de Carlos.')
    u=urlsplit(raw)
    if u.scheme not in {'postgres','postgresql'} or not u.hostname or not u.path.strip('/'):
        raise RuntimeError('DATABASE_URL PostgreSQL inválida.')
    env={**os.environ,'DB_ENGINE':'postgres','DJANGO_SETTINGS_MODULE':'config.settings.base','PYTHONDONTWRITEBYTECODE':'1',
         'POSTGRES_DB':unquote(u.path.lstrip('/')),'POSTGRES_USER':unquote(u.username or ''),'POSTGRES_PASSWORD':unquote(u.password or ''),
         'POSTGRES_HOST':u.hostname,'POSTGRES_PORT':str(u.port or 5432),'PGOPTIONS':'-c search_path=public'}
    if parse_qs(u.query).get('sslmode'):env['PGSSLMODE']=parse_qs(u.query)['sslmode'][0]
    return raw,env

def source_contract():
    system=Path(os.environ.get('SIGD_SYSTEM_DIR',ROOT.parent/'sigd-sistema')).resolve()
    manifest=json.loads((ROOT/'modelo/chen-v2/system-contract.json').read_text(encoding='utf8'))
    errors=[]
    for name,expected in manifest['files'].items():
        p=system/name
        if not p.is_file():errors.append(name+': no existe');continue
        actual=hashlib.sha256(p.read_text(encoding='utf-8-sig').replace('\r\n','\n').encode()).hexdigest()
        if actual!=expected:errors.append(name+': cambió respecto al contrato verificado')
    if errors:raise RuntimeError('Contrato del sistema diferente. Revisar antes de migrar; no se editará el sistema.\n'+'\n'.join(errors))
    return system

def migrate():
    url,env=environment();system=source_contract()
    with psycopg.connect(url,autocommit=True) as db:
        db.execute('SET search_path=public')
        db.execute('SELECT pg_advisory_lock(729102028)')
        try:
            for table,required in [('users',{'numero_empleado','correo','password'}),('periods',{'clave','inicio','fin'})]:
                cols={r[0] for r in db.execute('SELECT column_name FROM information_schema.columns WHERE table_schema=%s AND table_name=%s',('public',table))}
                if cols and not required<=cols:
                    raise RuntimeError(f'public.{table} pertenece a otro contrato (por ejemplo Node legado). No se renombra, elimina ni convierte automáticamente. Respaldar y migrar a una base Django/Chen separada antes de importar datos revisados.')
            # La autoridad sobre users, roles, assignments, periods y sesiones técnicas es Django.
            subprocess.run([sys.executable,str(system/'backend/manage.py'),'migrate','--noinput','--settings=config.settings.base'],cwd=system/'backend',env=env,check=True)
            db.execute('CREATE TABLE IF NOT EXISTS chen_migrations(name text PRIMARY KEY,sha256 char(64) NOT NULL,applied_at timestamptz NOT NULL DEFAULT now())')
            for p in sorted((ROOT/'migrations/chen').glob('*.sql')):
                raw=p.read_bytes();digest=hashlib.sha256(raw).hexdigest()
                previous=db.execute('SELECT sha256 FROM chen_migrations WHERE name=%s',(p.name,)).fetchone()
                if previous:
                    if previous[0]!=digest:raise RuntimeError('Migración aplicada modificada: '+p.name)
                    print('Ya aplicada:',p.name);continue
                with db.transaction():
                    db.execute(raw.decode('utf-8-sig'))
                    db.execute('INSERT INTO chen_migrations(name,sha256) VALUES(%s,%s)',(p.name,digest))
                print('Aplicada:',p.name)
        finally:db.execute('SELECT pg_advisory_unlock(729102028)')
    print('Chen V2 preparado; núcleo Django conservado. El sistema no fue editado.')

if __name__=='__main__':
    try:migrate()
    except Exception as e:print(str(e),file=sys.stderr);sys.exit(1)
