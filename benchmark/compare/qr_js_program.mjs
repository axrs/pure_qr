// Measures the `qr` library of Paul Miller and writes a JSON list to stdout: the average time of each workload,
// in microseconds. The arguments are the folder of the library, the data folder and the length of the measurement
// in milliseconds.
import { readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [library, folder, milliseconds] = process.argv.slice(2);
const load = (file) => import(pathToFileURL(resolve(library, 'src', file)).href);
const { encodeQR } = await load('index.ts');
const { decodeQR } = await load('decode.ts');

function operationOf({ name, text, version, image, side }) {
  if (image === null) {
    const options = { ecc: 'medium', version, border: 2 };
    const size = encodeQR(text, 'raw', options).length;
    if (size !== 17 + 4 * version + 4) throw new Error(`${name}: the size is ${size}`);
    return () => encodeQR(text, 'raw', options);
  }

  // The library reads the brightness from the first plane of I420. The other two planes have no colour.
  const gray = readFileSync(join(folder, image));
  const data = new Uint8Array(side * side * 1.5).fill(128);
  data.set(gray);
  const source = { width: side, height: side, data };
  const options = { format: 'I420' };
  return () => {
    if (decodeQR(source, options) !== text) throw new Error(`${name}: the text is wrong`);
  };
}

function run(operation, window) {
  const start = performance.now();
  let count = 0;
  let elapsed = 0;
  while (elapsed < window) {
    operation();
    count++;
    elapsed = performance.now() - start;
  }
  return (elapsed * 1000) / count;
}

const window = Number(milliseconds);
const workloads = JSON.parse(readFileSync(join(folder, 'workloads.json'), 'utf8'));
const times = workloads.map((workload) => {
  const operation = operationOf(workload);
  // The warm-up lets the compiler optimize the code before the measurement.
  run(operation, window / 4);
  return run(operation, window);
});
console.log(JSON.stringify(times));
