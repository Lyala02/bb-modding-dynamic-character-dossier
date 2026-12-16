// Coherent rejects block-level function declarations in strict code even when
// modern Node and Acorn accept them. Check ES5 syntax and that additional rule.
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
let acorn;
try {
    acorn = require('acorn');
} catch (error) {
    const source = process.binding('natives')['internal/deps/acorn/acorn/dist/acorn'];
    if (!source) throw new Error('This check requires Acorn or a Node runtime that bundles it.');
    const context = {exports: {}, module: {exports: {}}};
    vm.runInNewContext(source, context, {filename: 'node-bundled-acorn.js'});
    acorn = context.exports;
}

function strictBody(body) {
    for (const statement of body) {
        if (statement.type !== 'ExpressionStatement' || typeof statement.directive !== 'string') break;
        if (statement.directive === 'use strict') return true;
    }
    return false;
}

function validate(source, filename) {
    const tree = acorn.parse(source, {ecmaVersion: 5, sourceType: 'script', locations: true});
    function visit(node, parent, grandparent, inheritedStrict) {
        const functionNode = /^(FunctionDeclaration|FunctionExpression)$/.test(node.type);
        const strict = inheritedStrict || (node.type === 'Program' && strictBody(node.body)) ||
            (functionNode && strictBody(node.body.body));
        if (node.type === 'FunctionDeclaration' && inheritedStrict) {
            const sourceElement = parent.type === 'Program' ||
                (parent.type === 'BlockStatement' && grandparent &&
                 /^(FunctionDeclaration|FunctionExpression)$/.test(grandparent.type) && grandparent.body === parent);
            if (!sourceElement) throw new SyntaxError(filename + ':' + node.loc.start.line +
                ': Functions cannot be declared in a nested block in strict mode');
        }
        for (const value of Object.values(node)) {
            if (Array.isArray(value)) {
                for (const child of value) if (child && typeof child.type === 'string') visit(child, node, parent, strict);
            } else if (value && typeof value.type === 'string') visit(value, node, parent, strict);
        }
    }
    visit(tree, null, null, false);
}

assert.throws(() => validate('(function(){"use strict"; if (true) { function f() {} }})();', 'block'), /nested block/);
assert.throws(() => validate('"use strict"; function outer(){if(true){function inner(){}}}', 'inherited'), /nested block/);
assert.throws(() => validate('(function(){"use strict"; switch(1){case 1:function f() {}}})();', 'switch'), /nested block/);
validate('(function(){"use strict"; function f() {} if (true) { var g = function() {}; }})();', 'valid');
assert.throws(() => validate('const modern = () => 1;', 'modern'), error => error.name === 'SyntaxError');
const rejected=path.join(__dirname,'fixtures/rejected-native-dossier.js');
assert.throws(()=>validate(fs.readFileSync(rejected,'utf8'),'original native startup failure'),/nested block/);

const root = process.argv[2] || path.join(__dirname, '..', 'mod', 'ui');
const files = [];
function collect(directory) {
    for (const entry of fs.readdirSync(directory, {withFileTypes: true})) {
        const filename = path.join(directory, entry.name);
        if (entry.isDirectory()) collect(filename);
        else if (entry.name.endsWith('.js')) files.push(filename);
    }
}
if (fs.statSync(root).isFile()) files.push(root); else collect(root);
assert(files.length, 'No runtime JavaScript found');
for (const filename of files) validate(fs.readFileSync(filename, 'utf8'), filename);
console.log('PASS ' + (files.length + 6) + ' native ES5 syntax checks (' + files.length + ' runtime files; exact rejected source retained)');
