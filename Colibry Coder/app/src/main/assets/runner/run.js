'use strict';
const statusBar = document.querySelector('#status');
const output = document.querySelector('#output');
const rootElement = document.querySelector('#root');
const tools = name => new URL('/_tools/' + name, location.href).href;
const extension = path => path.split('.').pop().toLowerCase();
const folder = path => path.slice(0, path.lastIndexOf('/') + 1);
let remaining = 64000;
let terminal = false, lines = 0, exitCode = null;
let pending = '', pendingKind = '', pendingCount = 0, flushTimer;
function flush() {
  clearTimeout(flushTimer);
  if (!pendingCount) return;
  const kind = pendingKind, text = pending;
  pending = ''; pendingCount = 0;
  send(kind,text);
}
// Only the isolated Coder runner opts in. Browser sessions have no native output channel.
function send(kind,text) {
  if (terminal) prompt('coder:terminal',JSON.stringify({kind,text}));
}
function stage(text) {
  flush();
  statusBar.textContent = text;
  send('stage',text);
}
const stringify = value => {
  if (typeof value !== 'object') return String(value);
  try { return JSON.stringify(value); } catch { return String(value); }
};
function write(text, error = false) {
  if (remaining <= 0) return;
  const value = String(text);
  let chunk = value.slice(0,remaining);
  const truncated = value.length > remaining || ++lines >= 500;
  remaining = truncated ? 0 : remaining - chunk.length;
  if (truncated || !remaining) chunk += '\n[output truncated]';
  if (terminal) {
    // Each prompt blocks the renderer. Coalesce bursts while preserving stream order.
    const kind = error ? 'error' : 'output';
    if (pendingCount && pendingKind !== kind) flush();
    if (!pendingCount) flushTimer = setTimeout(flush, 16);
    pendingKind = kind;
    pending += chunk + (chunk.endsWith('\n') ? '' : '\n');
    if (++pendingCount >= 64 || pending.length >= 8192 || lines === 1) flush();
  } else {
    const line = document.createElement('pre');
    line.textContent = chunk;
    if (error) line.className = 'error';
    output.append(line);
  }
}
const scripts = new Map();
function script(path) {
  if (!scripts.has(path)) scripts.set(path,new Promise((resolve,reject) => {
    const tag = document.createElement('script');
    tag.src = tools(path);
    tag.onload = resolve;
    tag.onerror = () => reject(Error('Unavailable offline tool: ' + path));
    document.head.append(tag);
  }));
  return scripts.get(path);
}
function order(project) {
  if (!project.target) return [{entry:project.entry,controllers:project.controllers}];
  const {targets} = JSON.parse(project.files['.colibry/project.json']);
  const done = new Set(), active = new Set(), result = [];
  function visit(name) {
    if (done.has(name)) return;
    if (active.has(name)) throw Error('Circular dependency at ' + name);
    if (!Object.hasOwn(targets,name)) throw Error('Missing target: ' + name);
    const task = targets[name];
    if (typeof task?.entry !== 'string' || typeof project.files[task.entry] !== 'string') throw Error('Missing entry for ' + name);
    active.add(name);
    for (const dep of task.depends || []) visit(dep);
    done.add(name);
    active.delete(name);
    result.push(task);
  }
  visit(project.target);
  return result;
}
function publicSite(files, task) {
  const base = task.root ? task.root.replace(/\/?$/, '/') : folder(task.entry);
  const site = Object.create(null);
  for (const [path,content] of Object.entries(files)) {
    if (!path.startsWith(base)) continue;
    const name = path.slice(base.length);
    if (name.split('/').some(part => part.startsWith('.')) || /^_(run|tools)\//.test(name)) continue;
    if (/\.(pem|key|sqlite|db|env|p12|pfx|jks|keystore|c|cc|cpp|cxx|h|hpp|py|sql|cs|java|kt|dart|rs|go|ex|exs)$/i.test(name)) continue;
    site[name] = content;
  }
  const start = task.entry.slice(base.length);
  if (!task.entry.startsWith(base) || typeof site[start] !== 'string') throw Error('HTML entry must be inside the preview root.');
  return {site,start,root:base};
}
function failure(error) {
  stage('Run stopped');
  write(terminal ? error?.message || error : error?.stack || error, true);
  flush();
}
window.addEventListener('error', event => failure(event.error || event.message));
window.addEventListener('unhandledrejection', event => failure(event.reason));
let browserSession = false;
async function runProject() {
  // Overlap loading the selected tool's bootstrap with parsing the project.
  const ext = new URLSearchParams(location.search).get('terminal');
  const bootstrap = {c:'clang-wasm/dist/clang-wasm.global.js',java:'java-wasm/dist/java-wasm.iife.js',
    kt:'kotlin-wasm/dist/kotlin-wasm.global.js',go:'go2js/build/go2js.js',cs:'blazor-wasm/blazor-wasm.js',
    dart:'dart-wasm/dist/dart-wasm.iife.js',py:'pyodide/pyodide.js'};
  const key = ['cc','cpp','cxx'].includes(ext) ? 'c' : ext;
  if (window.coderInput && Object.hasOwn(bootstrap,key)) script(bootstrap[key]).catch(()=>{});
  const project = await (window.coderSnapshot || fetch('/_run/input.json').then(r=>r.json()));
  delete window.coderSnapshot;
  if (window.coderInput) {
    project.runInput = (await window.coderInput).runInput;
    project.nativeTerminal = true;
    delete window.coderInput;
  }
  browserSession = project.browserSession === true;
  document.body.dataset.theme = project.theme || 'Midnight';
  terminal = !browserSession && project.nativeTerminal === true;
  const files = Object.assign(Object.create(null),project.files);
  const changes = Object.create(null);
  const tasks = order(project);
  let publication = {};
  const started = performance.now();
  for (const [index, task] of tasks.entries()) {
    const path = task.entry;
    const ext = extension(path);
    if (typeof files[path] !== 'string') throw Error(`Missing source: ${path}`);
    exitCode = null;
    stage(`${project.checkTypes ? 'Checking' : 'Running'} ${path} · ${index+1}/${tasks.length}`);
    if (ext === 'html' || ext === 'htm') {
      if (index !== tasks.length-1) throw Error('Preview must be the last step.');
      publication = publicSite(files, task);
      break;
    }
    const override = index === tasks.length - 1 ? project.runInput : undefined;
    const input = String(override ?? task.stdin ?? project.stdin ?? '');
    const standard = project.standards?.[ext === 'c' ? 'C' : 'C++'];
    const context = {files, path, ext, input, task, source:files[path], changes, standard};
    if (project.deferComponent && index === tasks.length - 1) {
      publication = {component:true};
    } else if (project.checkTypes) await checkTypes(files,path);
    else if (ext === 'sql') await sqlite(context);
    else if (ext === 'py') await python(context);
    else if (['css','jsx','tsx','ts','js','mjs'].includes(ext)) await webProgram(context);
    else await compiled(context);
    Object.assign(files, changes);
  }
  statusBar.textContent = `${tasks.at(-1).entry} · ${((performance.now()-started)/1000).toFixed(2)} s`;
  if (Object.keys(changes).length) write('Return to the editor to review generated files.');
  flush();
  if (!browserSession && prompt('coder:result', JSON.stringify({...publication,changes,exitCode})) !== 'ok') throw Error('Output rejected. Check Console and project size.');
}
runProject().catch(error=>{
  failure(error);
  // Keep the failure visible for inspection and discard all partial outputs.
  if (!browserSession) prompt('coder:result',JSON.stringify({failed:true,exitCode}));
});
