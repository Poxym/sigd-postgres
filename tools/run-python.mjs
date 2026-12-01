import {spawnSync} from 'node:child_process';
const p=spawnSync(process.env.SIGD_PYTHON||(process.platform==='win32'?'python':'python3'),process.argv.slice(2),{stdio:'inherit',env:{...process.env,PYTHONDONTWRITEBYTECODE:'1'}});
if(p.error)console.error('Configura SIGD_PYTHON:',p.error.message);
process.exit(p.status??1);
