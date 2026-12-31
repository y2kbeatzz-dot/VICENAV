import {cp,rm} from 'node:fs/promises';
import {build} from 'esbuild';
await rm('native-www',{recursive:true,force:true});
await cp('www','native-www',{recursive:true});
await build({entryPoints:['scripts/native-entry.js'],bundle:true,format:'esm',platform:'browser',target:['safari15','chrome90'],outfile:'native-www/app.js',logLevel:'info'});
console.log('Native bundle ready. All VICENAV assets are packaged locally.');
