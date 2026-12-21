'use strict';
const $ = id => document.getElementById(id);
const element = (tag, text, cls) => {
  const el = document.createElement(tag);
  if (text != null) el.textContent = text;
  if (cls) el.className = cls;
  return el;
};
function button(text, fn, cls) {
  const b = element('button', text, cls);
  b.onclick = fn;
  return b;
}
function card(name, detail, fn, tag) {
  const b = button('', fn, 'card');
  if (tag) b.append(element('em', tag));
  b.append(element('b', name), element('span', detail));
  return b;
}
function host(action, arg = '') {
  const response = JSON.parse(CoderHost.call(action, typeof arg === 'string' ? arg : JSON.stringify(arg)));
  if (response.error) throw Error(response.error);
  return response.value;
}
let toastTimer;
function notice(text) {
  clearTimeout(toastTimer);
  const box = $('notice');
  ($('sheet').open ? $('sheet') : document.body).append(box);
  box.textContent = text;
  box.hidden = false;
  toastTimer = setTimeout(() => box.hidden = true, 3600);
}
window.addEventListener('error', e => notice(e.message || 'Editor error'));
window.addEventListener('unhandledrejection', e => notice(e.reason?.message || String(e.reason)));
function closeSheet() { $('sheet').close(); }
$('close').onclick = closeSheet;
function sheet(title, ...children) {
  $('title').textContent = title;
  $('body').replaceChildren(...children);
  if (!$('sheet').open) $('sheet').showModal();
  $('sheet').scrollTop = 0;
}
function field(value, label) {
  const input = element('input');
  input.placeholder = label;
  input.setAttribute('aria-label', label);
  input.value = value;
  return input;
}
function ask(title, initial, fn, help = '') {
  const input = field(initial, title);
  const submit = () => {
    if (!input.value.trim()) return notice('Enter a name.');
    fn(input.value.trim());
    closeSheet();
  };
  input.onkeydown = e => { if (e.key === 'Enter') submit(); };
  sheet(title, element('p', help), input, button('Save', submit, 'primary'));
  input.select();
}
function confirmAction(title, detail, label, fn) {
  sheet(title, element('p', detail), button(label, () => { closeSheet(); fn(); }, 'primary'), button('Cancel', closeSheet));
}

const settings = {theme:'Midnight', size:15, wrap:false, browser:true, ...JSON.parse(localStorage.settings || '{}')};
const modes = {
  html:'htmlmixed',htm:'htmlmixed',svg:'xml',css:'css',js:'javascript',mjs:'javascript',jsx:'jsx',
  ts:'text/typescript',tsx:'text/typescript-jsx',json:'application/json',py:'python',sql:'text/x-sql',
  cpp:'text/x-c++src',cc:'text/x-c++src',hpp:'text/x-c++src',c:'text/x-csrc',h:'text/x-csrc',
  kt:'text/x-kotlin',java:'text/x-java',cs:'text/x-csharp',go:'go',rs:'rust',dart:'dart',md:'markdown',
  ex:'erlang',exs:'erlang'
};
const ext = name => name.split('.').pop().toLowerCase();
const runnable = path => /^(html?|m?js|[jt]sx|ts|py|sql|cpp|cc|c|kt|java|cs|go|rs|dart|exs?)$/.test(ext(path));
const configPath = '.colibry/project.json';
let project, cm, docs = new Map(), dirty = false, timer, changing = false;
const binary = path => typeof project.files[path] !== 'string';
const fileNames = () => Object.keys(project.files);
function applySettings() {
  document.documentElement.dataset.theme = settings.theme;
  document.documentElement.style.setProperty('--size', settings.size + 'px');
  localStorage.settings = JSON.stringify(settings);
  if (cm) { cm.setOption('lineWrapping', settings.wrap); cm.refresh(); }
}
applySettings();
function preferences() {
  const theme = element('select');
  theme.setAttribute('aria-label', 'Theme');
  ['Midnight Aurora','Emerald Abyss','Solar Flare','Neon · Cyberpunk','Nothing Phone'].forEach(name => theme.add(new Option(name,name.split(' ')[0])));
  theme.value = settings.theme;
  theme.onchange = () => { settings.theme = theme.value; applySettings(); };
  const size = field(settings.size, 'Font size');
  size.type = 'range'; size.min = 12; size.max = 26;
  const label = element('p', `Editor size · ${settings.size}px`);
  size.oninput = () => { settings.size = Number(size.value); label.textContent = `Editor size · ${size.value}px`; applySettings(); };
  sheet('Settings', theme, label, size, button(`Wrap lines · ${settings.wrap ? 'On' : 'Off'}`, () => {
    settings.wrap = !settings.wrap; applySettings(); preferences();
  }), button(`Preview · ${settings.browser ? 'Prefer Colibry Browser' : 'System WebView'}`, () => {
    settings.browser = !settings.browser; applySettings(); preferences();
  }), element('p','Browser opens a private copy of the site or component sources. Use System WebView for untrusted projects.'),
  button('Offline toolchains', async () => {
    const lock = await (await fetch('/_tools/packs.lock')).text();
    sheet('Bundled tools', element('p','Compilers run locally. Use an up-to-date System WebView. Larger Wasm tools need substantial RAM. Next.js and NestJS have limited previews; no Node or package registry.'),
      element('pre',lock.trim().split('\n').slice(1).map(l => l.split(' ').slice(0,2).join(' ')).join('\n')));
  }), element('p','Ctrl+S save · Ctrl+Enter run · Ctrl+F find · Ctrl+Space complete · Ctrl+G go to line'));
}
document.querySelector('.settings').onclick = preferences;

function home() {
  if (project && !save()) return;
  delete localStorage.current;
  project = null;
  docs.clear();
  $('work').hidden = true;
  $('home').hidden = false;
  const items = host('list');
  function filter() {
    const found = items.filter(p => p.name.toLowerCase().includes($('filter').value.toLowerCase()));
    $('projects').replaceChildren(...found.map(p => card(p.name,
      `${p.count} files · ${new Date(p.modified).toLocaleDateString()}`, () => load(p.id), p.entry || 'Project')));
    if (!found.length) $('projects').append(element('p', items.length ? 'No matching projects.' : 'Create a project from a starter or import an existing ZIP. Everything stays on this device.'));
  }
  $('filter').value = '';
  $('filter').oninput = filter;
  filter();
}
$('new').onclick = () => {
  const grid = element('div', null, 'grid');
  templates.forEach(([name, description, files, target]) => grid.append(card(name, description, () => {
    const input = field(name, 'Project name');
    input.maxLength = 64;
    const path = field('main.txt', 'Filename');
    const blank = name === 'Blank file';
    const create = () => {
      const source = blank ? {[path.value.trim()]:''} : files;
      const entry = Object.keys(source)[0];
      load(host('save', {name:input.value.trim(), files:source, entry, active:entry, target}));
      closeSheet();
    };
    sheet('New project', input, ...(blank ? [path] : []), element('p', description), button('Create', create, 'primary'));
    input.select();
  })));
  sheet('Choose a starter', grid);
};
$('import').onclick = () => sheet('Import a copy',
  element('p','Choose a folder or ZIP with up to 400 files and 8 MiB of data. Edits stay in Coder. Export a ZIP to take your changes elsewhere.'),
  button('Choose folder',()=>{closeSheet();host('folder');}),
  button('Choose ZIP',()=>{closeSheet();host('import');}));
$('homeButton').onclick = home;

function load(id) {
  const p = host('read', id);
  docs.clear();
  project = p;
  localStorage.current = id;
  $('home').hidden = true;
  $('work').hidden = false;
  $('projectName').textContent = p.name;
  $('saved').textContent = 'Saved';
  project.tabs = (p.tabs || []).filter(path => Object.hasOwn(p.files,path));
  project.positions = Object.assign(Object.create(null), p.positions);
  project.files = Object.assign(Object.create(null), p.files);
  dirty = false;
  updateTargets();
  activate(Object.hasOwn(p.files,p.active) ? p.active : p.entry || fileNames()[0]);
}
function updateTargets() {
  const picker = $('target');
  picker.replaceChildren();
  let targets = [];
  try { targets = Object.keys(JSON.parse(project.files[configPath] || '{}').targets || {}); } catch { /* editable */ }
  targets.forEach(name => picker.add(new Option('Task · ' + name, ':' + name)));
  const choices = fileNames().filter(p => !binary(p) && runnable(p) && !p.endsWith('.d.ts'));
  choices.forEach(path => {
    const experimental = /^(cpp|cc|c|kt|java|cs|go|rs|dart|exs?)$/.test(ext(path));
    picker.add(new Option(path + (experimental ? ' · Experimental' : ''), path));
  });
  if (!choices.length) picker.add(new Option('Choose a source file',''));
  if (!choices.includes(project.entry)) project.entry = choices.find(p => /(^|\/)index\.html$/.test(p)) || choices[0] || '';
  if (!targets.includes(project.target)) project.target = '';
  picker.value = project.target ? ':' + project.target : project.entry;
}
$('target').onchange = e => {
  const value = e.target.value;
  project.target = value.startsWith(':') ? value.slice(1) : '';
  if (!project.target) project.entry = value;
  mark();
};
function mark() {
  dirty = true;
  $('saved').textContent = 'Editing';
  clearTimeout(timer);
  timer = setTimeout(save, 480);
}
function save() {
  clearTimeout(timer);
  if (!project || !dirty) return true;
  try {
    if (cm) project.positions[project.active] = cm.getCursor();
    if (project.active === configPath) updateTargets();
    host('save', project);
    $('saved').textContent = 'Saved';
    dirty = false;
    return true;
  } catch (e) {
    $('saved').textContent = 'Unsaved';
    notice(e.message);
    return false;
  }
}
function refreshFiles() {
  const tab = path => button(path, () => activate(path), path === project.active ? 'selected' : '');
  $('tabs').replaceChildren(...project.tabs.map(tab));
  const tree = $('tree');
  tree.replaceChildren();
  const folders = new Map([['',tree]]);
  fileNames().sort().forEach(path => {
    const parts = path.split('/');
    const leaf = parts.pop();
    let parent = '';
    for (const dir of parts) {
      const key = parent + dir + '/';
      if (!folders.has(key)) {
        const folder = element('details');
        folder.open = true;
        folder.append(element('summary',dir));
        folders.get(parent).append(folder);
        folders.set(key,folder);
      }
      parent = key;
    }
    const b = tab(path); b.textContent = leaf;
    folders.get(parent).append(b);
  });
  $('tabs').querySelector('.selected')?.scrollIntoView({block:'nearest',inline:'nearest'});
}
function activate(path, line) {
  if (!Object.hasOwn(project.files,path)) return;
  if (docs.has(project.active) && cm.getDoc() === docs.get(project.active)) project.positions[project.active] = cm.getCursor();
  project.active = path;
  if (!project.tabs.includes(path)) project.tabs.push(path);
  changing = true;
  if (!docs.has(path)) {
    const text = binary(path) ? 'Binary asset · included in ZIP and preview' : project.files[path];
    docs.set(path, new CodeMirror.Doc(text, modes[ext(path)] || 'text/plain', 0, text.includes('\r\n') ? '\r\n' : '\n'));
  }
  cm.swapDoc(docs.get(path));
  cm.setOption('readOnly',binary(path));
  cm.setCursor(line ? {line:line-1,ch:0} : project.positions[path] || {line:0,ch:0});
  changing = false;
  if (innerWidth <= 740) $('files').classList.remove('visible');
  refreshFiles();
  cm.refresh();
  cm.scrollIntoView(cm.getCursor(),40);
  mark();
}
function newPath(name) {
  if (!name || name.length>220 || /[\\:?#\x00-\x1f]/.test(name) ||
      name.split('/').some(s => !s.trim() || s==='.' || s==='..')) throw Error('Use a relative path, such as src/main.py');
  if (Object.hasOwn(project.files,name)) throw Error('This file already exists.');
}
function addFile() {
  ask('New file','', name => {
    newPath(name);
    project.files[name] = '';
    updateTargets(); activate(name);
  }, 'Use / for folders, for example src/tools/math.py.');
}
$('add').onclick = addFile;
$('filesButton').onclick = () => { $('files').classList.toggle('visible'); cm.refresh(); };
$('fileMenu').onclick = () => {
  const old = project.active;
  const rename = copy => ask(copy ? 'Duplicate file' : 'Rename or move', old, name => {
    newPath(name); project.files[name] = project.files[old];
    if (!copy) {
      delete project.files[old]; docs.delete(old);
      project.tabs = project.tabs.filter(t => t !== old);
      if (project.entry === old) project.entry = name;
    }
    updateTargets(); activate(name);
  }, 'Update references in source and tasks after renaming.');
  sheet(old, button('New file',addFile), button('Rename or move',()=>rename(false)), button('Duplicate',()=>rename(true)),
    button('Close tab',() => {
      project.tabs = project.tabs.filter(t => t !== old);
      activate(project.tabs.at(-1) || fileNames().find(p => p !== old) || old);
      closeSheet();
    }),button('Delete file',()=>confirmAction('Delete file?',old,'Delete',()=>{
      if (fileNames().length === 1) return notice('Keep at least one file.');
      delete project.files[old]; docs.delete(old);
      project.tabs = project.tabs.filter(t => t !== old);
      updateTargets(); activate(project.tabs.at(-1) || fileNames()[0]);
    })));
};
function find() {
  const query = field(cm.getSelection().slice(0,100), 'Search project');
  const replace = field('', 'Replace with');
  const matches = element('div');
  const render = () => {
    matches.replaceChildren();
    if (!query.value) return;
    for (const path of fileNames().filter(p=>!binary(p))) {
      const lines = project.files[path].split('\n');
      for (let i=0; i<lines.length; i++) {
        if (!lines[i].includes(query.value)) continue;
        const col = lines[i].indexOf(query.value);
        const pos = {line:i,ch:col};
        matches.append(card(`${path}:${i+1}`,lines[i].slice(Math.max(0,col-30),col+80),()=>{
          closeSheet(); activate(path,i+1); cm.setSelection(pos,{line:i,ch:col+query.value.length});
        }));
        if (matches.childElementCount >= 60) return;
      }
    }
  };
  query.oninput = render;
  sheet('Find in files',query,replace,button('Review replace all',()=>{
    if (!query.value) return;
    const affected = fileNames().filter(p=>!binary(p) && project.files[p].includes(query.value));
    if (!affected.length) return notice('No matches.');
    confirmAction('Replace all?', `“${query.value}” → “${replace.value}” in ${affected.join(', ')}`, 'Replace',()=>{
      for (const path of affected) {
        project.files[path] = project.files[path].split(query.value).join(replace.value);
        docs.get(path)?.setValue(project.files[path]);
      }
      mark();
    });
  }),element('p','Case-sensitive · first 60 matching lines'),matches);
  render(); query.select();
}
$('search').onclick = find;
function jump() { ask('Go to line',String(cm.getCursor().line+1),n=>{cm.setCursor(Math.max(0,Number(n)-1)||0,0);cm.focus();}); }
$('input').onclick = () => {
  const text = element('textarea');
  text.value = project.stdin || ''; text.maxLength = 65536;
  sheet('Standard input',element('p','Supplied before Run. JavaScript and TypeScript can read globalThis.stdin. Input stays in the project on this device.'), text,
    button('Apply',()=>{ project.stdin=text.value; mark(); closeSheet(); },'primary'));
};
function run() {
  if (!save()) return;
  if (!project.entry && !project.target) return notice('Add an entry file first.');
  const {id,entry,target,stdin=''} = project;
  const start = browser => host('run',{id,entry,target,stdin,browser});
  const launch = () => {
    if (settings.browser && project.imported && (target || /\.(html?|[jt]sx|controller\.ts)$/i.test(entry))) {
      sheet('Preview imported code?',element('p','Browser opens a private copy of the public folder or component sources. Use it only for projects you trust. System WebView keeps the preview inside Coder, which has no internet permission.'),
        button('Open in Colibry Browser',()=>{closeSheet();start(true);},'primary'),
        button('Keep inside Coder',()=>{closeSheet();start(false);}));
    } else start(settings.browser);
  };
  if (target) confirmAction(`Run ${target}?`, project.files[configPath], 'Run tasks locally',launch);
  else launch();
}
function checkTypes() {
  if (!save()) return;
  closeSheet();
  host('run',{id:project.id,entry:project.active,stdin:'',checkTypes:true});
}
$('run').onclick = run;
$('tools').onclick = () => sheet(project.name,
  button('Save now',()=>{save();closeSheet();}),
  ...(['ts','tsx'].includes(ext(project.active)) ? [button('Check TypeScript types',checkTypes)] : []),
  button('Export ZIP',()=>{if(save()){host('export',project.id);closeSheet();}}),
  button('Rename project',()=>ask('Project name',project.name,n=>{project.name=n;$('projectName').textContent=n;mark();})),
  button('Edit tasks',()=>{
    if (!Object.hasOwn(project.files,configPath)) project.files[configPath]=JSON.stringify({targets:{Main:{entry:project.entry}}},null,2);
    activate(configPath);closeSheet();
  }),button('Go to line',jump),button('Settings',preferences),
  button('Delete project',()=>confirmAction('Delete project?',`${project.name} and all its files will be removed.`, 'Delete permanently',()=>{
    host('delete',project.id);dirty=false;home();
  })));

window.coderBack = () => {
  if ($('sheet').open) closeSheet();
  else if (!project) return false;
  else if (innerWidth <= 740 && $('files').classList.contains('visible')) $('files').classList.remove('visible');
  else home();
  return true;
};
window.coderEvent = (event,data) => {
  if (event === 'save') save();
  else if (event === 'import') {
    if (!project) load(data);
    else notice('Import complete. Open it from Projects.');
  }
  else if (event === 'jump' && project) { const {file,line}=JSON.parse(data); activate(file,line); }
  else if (event === 'generated') {
    const {id,files}=JSON.parse(data);
    if (project?.id !== id) return;
    const review = element('div');
    let previewBudget = 24000;
    for (const [path,content] of Object.entries(files)) {
      const details = element('details');
      const exists = Object.hasOwn(project.files,path);
      details.append(element('summary',`${exists ? 'Replace' : 'Create'} · ${path}`));
      const preview = value=>{
        if (typeof value !== 'string') return 'Binary file';
        const excerpt = value.slice(0,Math.min(previewBudget,2000));
        previewBudget -= excerpt.length;
        return excerpt + (excerpt.length < value.length ? '…' : '');
      };
      if (exists) details.append(element('small','CURRENT'),element('pre',preview(project.files[path])));
      details.append(element('small','GENERATED'),element('pre',preview(content)));
      review.append(details);
    }
    sheet('Apply generated files?',element('p','Expand a file for a preview. Applying replaces the listed files.'),review,button('Apply',()=>{
      const merged = Object.assign(Object.create(null),project.files,files);
      host('save',{...project,files:merged});
      project.files=merged;
      Object.keys(files).forEach(path=>docs.delete(path));
      closeSheet();updateTargets();activate(project.active);save();
    },'primary'),button('Discard',closeSheet));
  } else notice(data);
};

async function init() {
  const modes = ['xml','javascript','css','htmlmixed','jsx','python','sql','clike','dart','go','rust','erlang','markdown'];
  const addons = ['edit/closebrackets','edit/matchbrackets','fold/foldcode','fold/foldgutter','fold/brace-fold','fold/indent-fold','fold/xml-fold','hint/show-hint','hint/anyword-hint','selection/active-line'];
  await Promise.all([...modes.map(m=>`mode/${m}/${m}`), ...addons.map(m=>'addon/'+m)].map(path=>new Promise((resolve,reject)=>{
    const s = document.createElement('script');
    s.async=false; s.src=`/_tools/codemirror/${path}.js`; s.onload=resolve; s.onerror=()=>reject(Error(`Missing ${path}`)); document.head.append(s);
  })));
  const complete = () => cm.showHint({hint:CodeMirror.hint.anyword});
  cm=CodeMirror($('source'),{
    theme:'coder', lineNumbers:true, matchBrackets:true, autoCloseBrackets:true, styleActiveLine:true,
    lineWrapping:settings.wrap, tabSize:4, indentUnit:2, foldGutter:true, inputStyle:'contenteditable',
    gutters:['CodeMirror-linenumbers','CodeMirror-foldgutter'],
    extraKeys:{'Ctrl-S':save,'Ctrl-Enter':run,'Ctrl-F':find,'Ctrl-G':jump,'Ctrl-Space':complete,Tab:'indentMore','Shift-Tab':'indentLess'}
  });
  cm.on('change',()=>{
    if (!project || changing || binary(project.active)) return;
    project.files[project.active]=cm.getValue(); mark();
  });
  cm.on('cursorActivity',()=>{
    const cursor=cm.getCursor(); $('position').textContent=`Ln ${cursor.line+1} · Col ${cursor.ch+1}`;
  });
  const commands = { '↶':'undo', '↷':'redo', '⇥':'indentMore', '⇤':'indentLess', '←':'goCharLeft', '→':'goCharRight' };
  for (const key of [...Object.keys(commands),'Hint','{','}','(',')','[',']','<','>','/','=',';',':','"',"'",'`','_','|','&','!']) {
    const b=button(key,()=>{
      cm.focus();
      if (key==='Hint') complete();
      else if (commands[key]) cm.execCommand(commands[key]);
      else if (!binary(project.active)) cm.replaceSelection(key,'end');
    });
    b.onmousedown=e=>e.preventDefault();
    $('keys').append(b);
  }
  if (localStorage.current) {
    try { load(localStorage.current); return; } catch (e) { notice(e.message); }
  }
  home();
}
init();
