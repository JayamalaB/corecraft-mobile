import { writeFileSync, mkdirSync } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';
import { generateOpenApiDocument } from '../src/docs/registry.js';

const __dirname = dirname(fileURLToPath(import.meta.url));
const outDir = join(__dirname, '../openapi');
const outFile = join(outDir, 'openapi.json');

mkdirSync(outDir, { recursive: true });
const doc = generateOpenApiDocument();
writeFileSync(outFile, JSON.stringify(doc, null, 2));
console.log(`OpenAPI spec written to ${outFile}`);
