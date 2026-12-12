import fs from 'node:fs';
import path from 'node:path';
const files=['index.html','kitchen.html','admin.html','order-system.js','safra-config.js'];
fs.mkdirSync('dist',{recursive:true});
for(const f of files)fs.copyFileSync(f,path.join('dist',f));
console.log('SAFRA staging: '+files.length+' public files. No server source or database scripts published.');
