// Use the production registration order in both DOM and browser suites.
const fs = require('fs'), path = require('path');
const root = path.resolve(__dirname, '..');
const registration = fs.readFileSync(path.join(root, 'mod/dynamic_character_dossier/integration/ui.nut'), 'utf8');
const files = Array.from(registration.matchAll(/registerJS\("ui\/mods\/dynamic_character_dossier\/([^"]+)"\)/g), match => match[1]);
if (!files.length) throw Error('Missing dossier UI registrations');
function source(project) {
    return files.map(file => fs.readFileSync(path.join(project, 'mod/ui/mods/dynamic_character_dossier', file), 'utf8')).join('\n');
}
module.exports = {files, source};
