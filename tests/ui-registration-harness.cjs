const assert=require('assert'),fs=require('fs'),path=require('path');
const root=path.resolve(__dirname,'..'),loader=require('./ui-source.cjs');
assert.deepStrictEqual(loader.files,['dismissal.js','character_screen.js','dossier_actions.js','dossier_chronicle.js','dossier.js']);
for(const file of loader.files) assert(fs.statSync(path.join(root,'mod/ui/mods/dynamic_character_dossier',file)).isFile());
assert.strictEqual(loader.source(root).split('window.DCDView = {').length,2);
console.log('PASS 5 UI registration checks');
