'use strict';

const fs = require('node:fs/promises');

async function main() {
    const [modulePath, input, output] = process.argv.slice(2);
    if (!modulePath || !input || !output) throw new Error('Provide the Sharp module path, master PNG, and a new export path.');
    const sharp = require(modulePath);
    const data = await sharp(input).resize(56, 56, { kernel: 'lanczos3' }).ensureAlpha()
        .png({ compressionLevel: 9 }).toBuffer();
    await fs.writeFile(output, data, { flag: 'wx' });
}

main().catch(error => {
    console.error(error.message);
    process.exitCode = 1;
});
