const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(__dirname, '..');
const html = fs.readFileSync(path.join(root, 'public', 'index.html'), 'utf8');
const worker = fs.readFileSync(path.join(root, 'src', 'worker.js'), 'utf8');
const blocks = [...html.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script\s*>/gi)]
  .map(match => match[1])
  .filter(source => source.trim());

if (blocks.length === 0) throw new Error('public/index.html has no inline JavaScript');
const jsCode = blocks.join('\n;\n');
new Function(jsCode);

const exportMatch = jsCode.match(/Object\.assign\(window,\s*\{([\s\S]*?)\}\)/);
if (!exportMatch) throw new Error('No window event-handler export map was found');
const exported = exportMatch[1].split(',').map(name => name.trim()).filter(Boolean);
const missingDeclarations = exported.filter(name =>
  !new RegExp(`(?:async\\s+)?function\\s+${name}\\s*\\(`).test(jsCode),
);
if (missingDeclarations.length) {
  throw new Error(`Exported names have no IIFE-scope function declaration: ${missingDeclarations.join(', ')}`);
}

const browserGlobals = new Set(['document', 'window', 'navigator', 'alert', 'confirm', 'setTimeout', 'setInterval']);
const missingHandlers = [];
for (const match of html.matchAll(/on(?:click|submit|change|input)\s*=\s*"([^"]+)"/gi)) {
  const call = match[1].match(/^\s*([A-Za-z_$][\w$]*)\s*\(/);
  if (call && !browserGlobals.has(call[1]) && !exported.includes(call[1])) missingHandlers.push(call[1]);
}
if (missingHandlers.length) {
  throw new Error(`Inline handlers reference functions not exported on window: ${[...new Set(missingHandlers)].join(', ')}`);
}

const initializerValidator = worker.match(/if\(!(.+?)\.test\(username\)\) return json\(\{error:'管理員登入帳號/);
if (!initializerValidator) throw new Error('Worker initializer email validator was not found');
const validatorText = initializerValidator[1];
const validator = new RegExp(validatorText.slice(validatorText.indexOf('/') + 1, validatorText.lastIndexOf('/')));
if (!validator.test('jim072430@gmail.com')) throw new Error('Worker initializer email validator rejected a valid Gmail address');
if (!jsCode.includes("username:v('username').trim()") || !worker.includes('required(data.username')) {
  throw new Error('Initializer username field does not match between frontend and Worker');
}
if (!jsCode.includes("username:document.getElementById('username').value.trim()")
  || !worker.includes("required(d.username,'帳號'")
  || !jsCode.includes("username:document.getElementById('ruser').value.trim()")
  || !worker.includes("required(d.username,'登入帳號'")) {
  throw new Error('Login or registration username field does not match between frontend and Worker');
}

console.log(`Inline JS syntax OK (${blocks.length} block(s), ${jsCode.length} chars).`);
console.log(`Window exports verified in the same IIFE closure: ${exported.length}.`);
console.log('Inline event handler names verified.');
console.log('Init, login, and registration username contracts verified.');

async function smokeStartup() {
  const rootElement = { innerHTML: '' };
  const browserWindow = {};
  const context = {
    document: {
      querySelector: selector => selector === '#app' ? rootElement : null,
      getElementById: () => null,
    },
    window: browserWindow,
    sessionStorage: { getItem: () => null, setItem() {}, removeItem() {} },
    fetch: async () => ({
      status: 200,
      ok: true,
      headers: { get: () => 'application/json; charset=utf-8' },
      json: async () => ({ initialized: false }),
    }),
    setTimeout,
    clearInterval,
    setInterval,
    console,
  };
  vm.runInNewContext(jsCode, context, { timeout: 1000 });
  if (!rootElement.innerHTML.includes('正在連線')) {
    throw new Error('The loading skeleton was not rendered synchronously');
  }
  await new Promise(resolve => setTimeout(resolve, 0));
  if (!rootElement.innerHTML.includes('首次建立社區')) {
    throw new Error(`The setup screen did not render after the API response: ${rootElement.innerHTML.slice(0, 400)}`);
  }
  for (const name of exported) {
    if (typeof browserWindow[name] !== 'function') {
      throw new Error(`window.${name} is not a callable function`);
    }
  }
  console.log('Startup runtime smoke check OK (loading skeleton → setup screen).');
}

smokeStartup().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
