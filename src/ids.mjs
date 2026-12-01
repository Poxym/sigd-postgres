import {randomBytes} from 'node:crypto';
// RFC 9562, sección 5.7. Los identificadores históricos se conservan sin reescritura.
export function uuid7(now=Date.now()){
 if(!Number.isSafeInteger(now)||now<0||now>0xffffffffffff)throw new RangeError('Timestamp UUIDv7 inválido');
 const b=randomBytes(16);b.writeUIntBE(now,0,6);b[6]=(b[6]&15)|0x70;b[8]=(b[8]&63)|0x80;
 const s=b.toString('hex');return `${s.slice(0,8)}-${s.slice(8,12)}-${s.slice(12,16)}-${s.slice(16,20)}-${s.slice(20)}`;
}
