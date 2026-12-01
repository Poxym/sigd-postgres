import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
const script=fileURLToPath(new URL('./tools/migrate_chen.py',import.meta.url));
const result=spawnSync(process.env.SIGD_PYTHON||'python',[script],{stdio:'inherit',env:{...process.env,PYTHONDONTWRITEBYTECODE:'1'}});
if(result.error){console.error('Configura SIGD_PYTHON con el Python que tiene Django y psycopg instalados.');console.error(result.error.message)}
process.exit(result.status??1);
