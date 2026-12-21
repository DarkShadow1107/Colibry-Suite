'use strict';
const statusBar = document.querySelector('#status');
const output = document.querySelector('#output');
const rootElement = document.querySelector('#root');
const tools = name => new URL('/_tools/' + name, location.href).href;
const extension = path => path.split('.').pop().toLowerCase();
const folder = path => path.slice(0, path.lastIndexOf('/') + 1);
let remaining = 64000;
const stringify = value => {
  if (typeof value !== 'object') return String(value);
  try { return JSON.stringify(value); } catch { return String(value); }
};
function write(text, error = false) {
  if (remaining <= 0 || output.childElementCount > 500) return;
  const line = document.createElement('pre');
  line.textContent = String(text).slice(0,remaining);
  if (error) line.className = 'error';
  remaining -= line.textContent.length + 1;
  if (remaining <= 0) line.textContent += '\n[output truncated]';
  output.append(line);
}
function script(path) {
  return new Promise((resolve,reject) => {
    const tag = document.createElement('script');
    tag.src = tools(path);
    tag.onload = resolve;
    tag.onerror = () => reject(Error('Unavailable offline tool: ' + path));
    document.head.append(tag);
  });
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
    if (/\.(pem|key|sqlite|db|env|p12|pfx|jks|keystore)$/i.test(name)) continue;
    site[name] = content;
  }
  const start = task.entry.slice(base.length);
  if (!task.entry.startsWith(base) || typeof site[start] !== 'string') throw Error('HTML entry must be inside the preview root.');
  return {site,start,root:base};
}
function failure(error) {
  statusBar.textContent = 'Run stopped';
  write(error?.stack || error, true);
}
window.addEventListener('error', event => failure(event.error || event.message));
window.addEventListener('unhandledrejection', event => failure(event.reason));
let browserSession = false;
async function runProject() {
  const project = await (await fetch('/_run/input.json')).json();
  browserSession = project.browserSession === true;
  const files = Object.assign(Object.create(null),project.files);
  const changes = Object.create(null);
  const tasks = order(project);
  let publication = {};
  const started = performance.now();
  for (const [index, task] of tasks.entries()) {
    const path = task.entry;
    const ext = extension(path);
    if (typeof files[path] !== 'string') throw Error(`Missing source: ${path}`);
    statusBar.textContent = `Running ${path} · ${index+1}/${tasks.length}`;
    if (ext === 'html' || ext === 'htm') {
      if (index !== tasks.length-1) throw Error('Preview must be the last step.');
      publication = publicSite(files, task);
      break;
    }
    const input = String(task.stdin ?? project.stdin ?? '');
    const context = {files, path, ext, input, task, source:files[path], changes};
    if (project.deferComponent && index === tasks.length - 1) {
      window.resumeComponent = () => webProgram(context).catch(failure);
      publication = {component:true};
    } else if (project.checkTypes) await checkTypes(files,path);
    else if (ext === 'sql') await sqlite(context);
    else if (ext === 'py') await python(context);
    else if (['jsx','tsx','ts','js','mjs'].includes(ext)) await webProgram(context);
    else await compiled(context);
    Object.assign(files, changes);
  }
  statusBar.textContent = `${tasks.at(-1).entry} · ${((performance.now()-started)/1000).toFixed(2)} s`;
  if (Object.keys(changes).length) write('Return to the editor to review generated files.');
  if (!browserSession && prompt('coder:result', JSON.stringify({...publication,changes})) !== 'ok') throw Error('Output rejected. Check Console and project size.');
}
runProject().catch(error=>{
  failure(error);
  // Keep the failure visible for inspection and discard all partial outputs.
  if (!browserSession) prompt('coder:result','{}');
});
