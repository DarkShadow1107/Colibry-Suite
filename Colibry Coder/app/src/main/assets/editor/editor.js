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
  $('body').scrollTop = 0;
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
  const description = element(label==='Run tasks locally'?'pre':'p',detail);
  sheet(title,description,button(label, () => { closeSheet(); fn(); },
    label.startsWith('Delete')?'primary destructive':'primary'),button('Cancel',closeSheet,'ghost'));
}

const settings = {theme:'Midnight', size:15, wrap:false, ...JSON.parse(localStorage.settings || '{}')};
delete settings.browser;
const modes = {
  html:'htmlmixed',htm:'htmlmixed',svg:'xml',css:'css',js:'javascript',mjs:'javascript',jsx:'jsx',
  ts:'text/typescript',tsx:'text/typescript-jsx',json:'application/json',py:'python',sql:'text/x-sql',
  cpp:'text/x-c++src',cc:'text/x-c++src',cxx:'text/x-c++src',hpp:'text/x-c++src',c:'text/x-csrc',h:'text/x-csrc',
  kt:'text/x-kotlin',java:'text/x-java',cs:'text/x-csharp',go:'go',rs:'rust',dart:'dart',md:'markdown',
  ex:'erlang',exs:'erlang'
};
const ext = name => name.split('.').pop().toLowerCase();
const webEntry = path => /^(html?|css|m?js|[jt]sx|ts)$/.test(ext(path));
const runnable = path => webEntry(path) || /^(py|sql|cpp|cxx|cc|c|kt|java|cs|go|rs|dart|exs?)$/.test(ext(path));
function selectedTask() {
  if (!project.target) return project;
  try { return JSON.parse(project.files[configPath]).targets[project.target] || {}; }
  catch { return {}; }
}
function selectedEntry() {
  const path = selectedTask().entry;
  return typeof path === 'string' ? path : '';
}
const terminalTools = {c:'Clang',cpp:'Clang',cc:'Clang',cxx:'Clang',java:'Java',kt:'Kotlin',
  cs:'C#',go:'Go',rs:'Rust',dart:'Dart',ex:'Elixir',exs:'Elixir',py:'Python'};
function updateRunButton() {
  const path = selectedEntry();
  const preview = webEntry(path);
  const type = ext(path);
  const destination = preview ? 'Colibry Browser'
    : type === 'sql' ? 'SQLite results' : type === 'dart' && (selectedTask().engine === 'flutter' ||
      project.files[path]?.includes?.('package:flutter/')) ? 'Flutter preview'
    : `Terminal · ${terminalTools[type] || 'Local'}`;
  $('destination').textContent = path ? destination : 'Select a target';
  $('destination').title = destination;
  $('input').replaceChildren(icon('settings'), /^(c|cpp|cc|cxx)$/.test(type) ? 'Run options' : 'Input');
  $('input').hidden = !project.target && /^(html?|css|sql|go|dart|exs?)$/.test(type);
  $('run').replaceChildren(icon(preview?'preview':'run'), preview?'Preview':'Run');
  $('run').title = `${preview ? 'Preview' : 'Run'} · ${destination}`;
  $('run').disabled = !path;
}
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
  const palette = element('div',null,'palette');
  for (const name of ['Midnight','Emerald','Solar','Neon','Nothing']) {
    const swatch = button(name,()=>{
      settings.theme = name;
      applySettings();
      for (const item of palette.children) item.setAttribute('aria-pressed',String(item===swatch));
    });
    swatch.dataset.theme = name;
    swatch.setAttribute('aria-pressed',String(settings.theme===name));
    palette.append(swatch);
  }
  const size = field(settings.size, 'Font size');
  size.type = 'range'; size.min = 12; size.max = 26;
  const label = sectionHeading(`Editor size · ${settings.size}px`);
  const sample = element('div',null,'sample');
  sample.append(element('span','const ','cm-keyword'),element('span','message','cm-def'),' = ',element('span','"Hello!"','cm-string'));
  size.oninput = () => { settings.size = Number(size.value); label.textContent = `Editor size · ${size.value}px`; applySettings(); };
  const shortcuts = element('details',null,'guide');
  shortcuts.append(element('summary','Keyboard shortcuts'));
  for (const [key,label] of [['S','Save'],['Enter','Run'],['F','Find'],['Space','Complete'],['G','Go to line']]) {
    const row = element('div',null,'row');
    row.append(element('span',label,'grow'),element('kbd','Ctrl + '+key));
    shortcuts.append(row);
  }
  sheet('Settings',sectionHeading('Theme'),palette,label,sample,size,
  toggleRow('Wrap long lines',settings.wrap,value=>{settings.wrap=value;applySettings();}),
  sectionHeading('Web previews'),element('p','Web projects open in Colibry Browser. Programs and type checks stay in Coder.'),
  sectionHeading('Tools & help'),shortcuts,actionRow('Offline toolchains','terminal', async () => {
    const lock = await (await fetch('/_tools/packs.lock')).text();
    sheet('Bundled tools', element('p','Compilers run locally. Use an up-to-date System WebView. Larger Wasm tools need substantial RAM. Next.js and NestJS have limited previews; no Node or package registry.'),
      element('pre',lock.trim().split('\n').slice(1).map(l => l.split(' ').slice(0,2).join(' ')).join('\n')),
      button('Back to settings',preferences));
  }));
}
document.querySelector('.settings').onclick = preferences;

function home() {
  if (project && !save()) return;
  delete localStorage.current;
  project = null;
  docs.clear();
  $('work').hidden = true;
  $('home').hidden = false;
  library(host('list'));
}
$('new').onclick = starters;
$('import').onclick = () => sheet('Import a copy',
  element('p','Choose a folder or ZIP with up to 400 files and 8 MiB of data. Edits stay in Coder. Export a ZIP to take your changes elsewhere.'),
  actionRow('Choose folder','folder',()=>{closeSheet();host('folder');}),
  actionRow('Choose ZIP','zip',()=>{closeSheet();host('import');}));
$('homeButton').onclick = home;

function load(id) {
  const p = host('read', id);
  docs.clear();
  project = p;
  localStorage.current = id;
  $('home').hidden = true;
  $('work').hidden = false;
  $('fileFilter').value = '';
  $('files').classList.remove('visible');
  collapsed.clear();
  focusMode(false);
  $('projectName').textContent = p.name;
  saveState('Saved');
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
    const experimental = /^(cpp|cxx|cc|c|kt|java|cs|go|rs|dart|exs?)$/.test(ext(path));
    picker.add(new Option(path + (experimental ? ' · Experimental' : ''), path));
  });
  if (!choices.length) picker.add(new Option('Choose a source file',''));
  if (!choices.includes(project.entry)) project.entry = choices.find(p => /(^|\/)index\.html?$/i.test(p)) ||
    choices.find(p => /(^|\/)main\./i.test(p)) || choices.find(p => ext(p) !== 'css') || choices[0] || '';
  if (!targets.includes(project.target)) project.target = '';
  picker.value = project.target ? ':' + project.target : project.entry;
  updateRunButton();
}
$('target').onchange = e => {
  const value = e.target.value;
  project.target = value.startsWith(':') ? value.slice(1) : '';
  if (!project.target) project.entry = value;
  updateRunButton();
  mark();
};
function saveState(state) {
  $('saved').textContent = state;
  $('saved').dataset.state = state;
}
function mark() {
  dirty = true;
  saveState('Editing');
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
    saveState('Saved');
    dirty = false;
    return true;
  } catch (e) {
    saveState('Unsaved');
    notice(e.message);
    return false;
  }
}
const collapsed = new Set();
function closeTab(path) {
  if (project.tabs.length===1 && fileNames().length===1) return;
  const index = project.tabs.indexOf(path);
  project.tabs = project.tabs.filter(t=>t!==path);
  if (path===project.active) activate(project.tabs[index] || project.tabs.at(-1) || fileNames().find(p=>p!==path));
  else { refreshFiles();mark(); }
}
function refreshFiles() {
  const canClose = fileNames().length>1;
  const tabs = project.tabs.map(path=>{
    const item = element('div',null,'tab'+(path===project.active?' selected':''));
    const tab = button('',()=>activate(path));
    tab.append(badge(path),element('span',path,'tabName'));
    tab.title = path;
    if (path===project.active) tab.setAttribute('aria-current','page');
    item.append(tab);
    if (canClose && path===project.active) {
      const close = button('',()=>closeTab(path),'tabClose');
      close.setAttribute('aria-label','Close '+path);
      close.append(icon('close'));
      item.append(close);
    }
    return item;
  });
  $('tabs').replaceChildren(...tabs);
  revealTab();
  refreshTree();
}
function revealTab() {
  const strip = $('tabs'), active = strip.querySelector('.selected');
  if (!active || !strip.clientWidth) return;
  const bounds = strip.getBoundingClientRect(), tab = active.getBoundingClientRect();
  if (tab.right > bounds.right) strip.scrollLeft += tab.right - bounds.right;
  else if (tab.left < bounds.left) strip.scrollLeft -= bounds.left - tab.left;
}
function refreshTree() {
  const tree = $('tree');
  const term = $('fileFilter').value.trim().toLowerCase();
  tree.replaceChildren();
  const folders = new Map([['',tree]]);
  fileNames().sort().forEach(path => {
    if (!path.toLowerCase().includes(term)) return;
    const parts = path.split('/');
    const leaf = parts.pop();
    let parent = '';
    for (const dir of parts) {
      const key = parent + dir + '/';
      if (!folders.has(key)) {
        const folder = element('details');
        folder.open = !!term || !collapsed.has(key);
        const summary = element('summary',dir);
        summary.prepend(icon('folder'));
        folder.append(summary);
        folder.ontoggle = ()=>{
          if (!folder.isConnected || term) return;
          if (folder.open) collapsed.delete(key); else collapsed.add(key);
        };
        folders.get(parent).append(folder);
        folders.set(key,folder);
      }
      parent = key;
    }
    const b = button('',()=>activate(path),path===project.active?'selected':'');
    b.append(badge(path),element('span',leaf));
    b.title = path;
    folders.get(parent).append(b);
  });
  if (!tree.childElementCount) tree.append(element('p','No matching files.'));
}
$('fileFilter').oninput = refreshTree;
function syncExplorer() {
  const visible = getComputedStyle($('files')).display!=='none';
  $('filesButton').setAttribute('aria-expanded',String(visible));
  revealTab();
  if (cm) cm.refresh();
}
function focusMode(value) {
  $('work').classList.toggle('focused',value);
  $('focusMode').replaceChildren(icon(value?'shrink':'expand'));
  $('focusMode').setAttribute('aria-pressed',String(value));
  $('focusMode').title = value?'Exit focus mode':'Focus mode';
  syncExplorer();
}
$('focusMode').onclick = ()=>focusMode(!$('work').classList.contains('focused'));
$('scrim').onclick = ()=>{ $('files').classList.remove('visible');syncExplorer(); };
window.addEventListener('resize',()=>{ if (project) syncExplorer(); });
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
  updatePosition();
  changing = false;
  if (innerWidth <= 740 && $('files').classList.contains('visible')) $('scrim').click();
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
$('filesButton').onclick = () => { $('files').classList.toggle('visible'); syncExplorer(); };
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
  sheet(old, ...(!binary(old) && runnable(old) && !old.endsWith('.d.ts') ? [
    button(webEntry(old) ? 'Preview this file' : 'Run this file',()=>{
      closeSheet(); project.target=''; project.entry=old; updateTargets(); mark(); run();
    },'primary')] : []),
    sectionHeading('File actions'),actionRow('New file','plus',addFile), actionRow('Rename or move','edit',()=>rename(false)), actionRow('Duplicate','copy',()=>rename(true)),
    actionRow('Close tab','close',() => {
      closeTab(old);
      closeSheet();
    }),actionRow('Delete file','delete',()=>confirmAction('Delete file?',old,'Delete',()=>{
      if (fileNames().length === 1) return notice('Keep at least one file.');
      delete project.files[old]; docs.delete(old);
      project.tabs = project.tabs.filter(t => t !== old);
      updateTargets(); activate(project.tabs.at(-1) || fileNames()[0]);
    }),true));
};
function find() {
  const {box,input:query} = searchField('Search project');
  query.value = cm.getSelection().slice(0,100);
  const replace = field('', 'Replace with');
  const matches = element('div',null,'matches');
  const count = element('p');
  count.setAttribute('role','status');
  const render = () => {
    matches.replaceChildren();
    count.textContent = query.value?'No matches':'Search all text files · case-sensitive';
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
        count.textContent = `${matches.childElementCount} matching ${matches.childElementCount===1?'line':'lines'}`;
        if (matches.childElementCount >= 60) {count.textContent='First 60 matching lines';return;}
      }
    }
  };
  query.oninput = render;
  sheet('Find in files',box,replace,button('Review replace all',()=>{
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
  }),count,matches);
  render(); query.select();
}
$('search').onclick = find;
function jump() { ask('Go to line',String(cm.getCursor().line+1),n=>{cm.setCursor(Math.max(0,Number(n)-1)||0,0);cm.focus();}); }
$('position').onclick = jump;
$('input').onclick = () => {
  const type = ext(selectedEntry());
  const clang = /^(c|cpp|cc|cxx)$/.test(type);
  const language = type === 'c' ? 'C' : 'C++';
  const standard = element('select',null,'standard');
  standard.setAttribute('aria-label','Language standard');
  if (clang) {
    standard.add(new Option('Clang default',''));
    for (const year of type === 'c' ? [11,17,23] : [11,14,17,20,23])
      standard.add(new Option(`${language}${year} · GNU extensions`,(type==='c'?'gnu':'gnu++')+year));
    standard.value = project.standards?.[language] || '';
  }
  const text = element('textarea',null,'stdin');
  text.setAttribute('aria-label','Standard input');
  text.placeholder = 'One line per input. Leave empty for no input.';
  text.value = project.stdin || ''; text.maxLength = 65536;
  sheet(clang ? `${language} run options` : 'Standard input',
    ...(clang ? [element('label','Language standard for this project'),standard,element('label','Standard input')] : []),
    element('p',webEntry(selectedEntry()) ? 'Standalone modules can read globalThis.stdin. Browser receives this text when you preview a module.' :
      'Supplied before execution. Choose Input in Terminal to try another value without editing the project.'),
    ...(project.target ? [element('p','Explicit task settings override project defaults.')] : []), text,
    button('Apply',()=>{
      if (clang) project.standards = {...project.standards,[language]:standard.value};
      project.stdin=text.value; mark(); closeSheet();
    },'primary'));
};
function run() {
  if (!save()) return;
  if (!project.entry && !project.target) return notice('Add an entry file first.');
  const {id,entry,target,stdin=''} = project;
  const web = webEntry(selectedEntry());
  const start = () => host('run',{id,entry,target,stdin,theme:settings.theme,standards:project.standards,browser:web});
  const launch = () => {
    if (project.imported && web) {
      sheet('Preview imported code?',element('p','Colibry Browser receives a temporary copy of the site or web sources, assets and module input. Open only projects you trust.'),
        button('Open in Colibry Browser',()=>{closeSheet();start();},'primary'),
        button('Cancel',closeSheet));
    } else start();
  };
  if (target) confirmAction(`Run ${target}?`, project.files[configPath], 'Run tasks locally',launch);
  else launch();
}
function checkTypes() {
  if (!save()) return;
  closeSheet();
  host('run',{id:project.id,entry:project.active,stdin:'',theme:settings.theme,checkTypes:true});
}
$('run').onclick = run;
$('tools').onclick = () => sheet(project.name,
  sectionHeading('Project'),actionRow('Save now','save',()=>{if(save())closeSheet();}),
  actionRow('Export ZIP','export',()=>{if(save()){host('export',project.id);closeSheet();}}),
  actionRow('Rename project','edit',()=>ask('Project name',project.name,n=>{project.name=n;$('projectName').textContent=n;mark();})),
  sectionHeading('Workspace'),
  ...(['ts','tsx'].includes(ext(project.active)) ? [actionRow('Check TypeScript types','check',checkTypes)] : []),
  actionRow('Edit tasks','terminal',()=>{
    if (!Object.hasOwn(project.files,configPath)) project.files[configPath]=JSON.stringify({targets:{Main:{entry:project.entry}}},null,2);
    activate(configPath);closeSheet();
  }),actionRow('Go to line','code',jump),actionRow('Settings','settings',preferences),
  actionRow('Delete project','delete',()=>confirmAction('Delete project?',`${project.name} and all its files will be removed.`, 'Delete permanently',()=>{
    host('delete',project.id);dirty=false;home();
  }),true));

window.coderBack = () => {
  if ($('sheet').open) closeSheet();
  else if (!project) return false;
  else if ($('work').classList.contains('focused')) focusMode(false);
  else if (innerWidth <= 740 && $('files').classList.contains('visible')) $('scrim').click();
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
    const review = element('div',null,'review');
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

function updatePosition() {
  const cursor=cm.getCursor();
  $('position').textContent=cm.somethingSelected() ? `${Math.abs(cm.indexFromPos(cm.getCursor('to'))-cm.indexFromPos(cm.getCursor('from')))} selected` : `Ln ${cursor.line+1} · Col ${cursor.ch+1}`;
  $('keys').classList.toggle('selection',cm.somethingSelected());
}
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
    extraKeys:{'Ctrl-A':'selectAll','Ctrl-S':save,'Ctrl-Enter':run,'Ctrl-F':find,'Ctrl-G':jump,'Ctrl-Space':complete,Tab:'indentMore','Shift-Tab':'indentLess'}
  });
  cm.on('change',()=>{
    if (!project || changing || binary(project.active)) return;
    project.files[project.active]=cm.getValue(); mark();
  });
  cm.on('cursorActivity',updatePosition);
  for (const action of ['Select all','Paste','Copy','Cut','Delete']) {
    const b = button(action,()=>{
      cm.focus();
      if (binary(project.active)) return notice('Binary files are read-only.');
      if (action==='Select all') return cm.execCommand('selectAll');
      if (action==='Paste') return cm.replaceSelection(host('paste'),'end','paste');
      if (!cm.somethingSelected()) return notice('Select text first.');
      if (action!=='Delete') host('copy',cm.getSelection());
      if (action!=='Copy') cm.replaceSelection('','end','cut');
    },'editAction');
    b.onmousedown=e=>e.preventDefault();
    $('keys').append(b);
  }
  const commands = { '↶':'undo', '↷':'redo', '⇥':'indentMore', '⇤':'indentLess', '←':'goCharLeft', '→':'goCharRight' };
  for (const key of [...Object.keys(commands),'Hint','{','}','(',')','[',']','<','>','/','=',';',':','"',"'",'`','_','|','&','!']) {
    const b=button(key,()=>{
      cm.focus();
      if (key==='Hint') complete();
      else if (commands[key]) cm.execCommand(commands[key]);
      else if (!binary(project.active)) cm.replaceSelection(key,'end');
    });
    if (commands[key]) b.setAttribute('aria-label',commands[key].replace(/[A-Z]/g,c=>' '+c.toLowerCase()));
    if (key==='↶' || key==='↷') b.replaceChildren(icon(commands[key]));
    b.onmousedown=e=>e.preventDefault();
    $('keys').append(b);
  }
  if (localStorage.current) {
    try { load(localStorage.current); return; } catch (e) { notice(e.message); }
  }
  home();
}
init();
