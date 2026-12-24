'use strict';
// Only predefined paths become SVG. Project strings are always text nodes.
const paths = {
  code:'M7 6l-5 6 5 6m10-12 5 6-5 6M14 3l-4 18',
  plus:'M12 5v14M5 12h14', close:'M6 6l12 12M6 18L18 6',
  search:'M18 10.5a7.5 7.5 0 1 1-15 0 7.5 7.5 0 1 1 15 0ZM16 16l5 5',
  settings:'M3 6h5m4 0h9M3 12h12m4 0h2M3 18h3m4 0h11M12 6a2 2 0 1 1-4 0 2 2 0 1 1 4 0ZM19 12a2 2 0 1 1-4 0 2 2 0 1 1 4 0ZM10 18a2 2 0 1 1-4 0 2 2 0 1 1 4 0Z',
  import:'M12 3v12m-5-5 5 5 5-5M4 15v5h16v-5',
  export:'M12 15V3m-5 5 5-5 5 5M4 15v5h16v-5',
  back:'M20 12H4m7-7-7 7 7 7', right:'M9 5l7 7-7 7',
  more:'M5 12h.2M12 12h.2M19 12h.2',
  folder:'M2 7V5h7l3 3h10v12H2ZM2 11h20',
  file:'M5 2h9l5 5v15H5ZM14 2v6h5M9 12h6m-6 4h6',
  device:'M6 3h12v18H6ZM11 18h2', run:'M6 4l13 8-13 8Z',
  preview:'M5 19 19 5M6 5h13v13',
  expand:'M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6',
  shrink:'M9 3v6H3m18 0h-6V3m0 18v-6h6M3 15h6v6',
  pin:'M14 3l7 7-4 1-4 5-1 4-8-8 4-1 5-4ZM8 16l-6 6',
  save:'M4 3h13l4 4v14H4ZM8 3v6h8V3M8 21v-7h9v7',
  edit:'M4 16 17 3l4 4L8 20l-5 1ZM14 6l4 4',
  delete:'M3 6h18M9 6V3h6v3m-10 0 1 15h12l1-15m-9 4v7m4-7v7',
  copy:'M8 8h12v13H8ZM4 16V3h11', check:'M4 12l5 5L20 6',
  terminal:'M4 6l6 6-6 6m9 0h7', zip:'M4 4h16v16H4Zm0 5h16m-10 4h4',
  undo:'M9 5l-6 6 6 6M3 11h12q6 0 6 8', redo:'M15 5l6 6-6 6m6-6H9q-6 0-6 8'
};
function icon(name) {
  const svg = document.createElementNS('http://www.w3.org/2000/svg','svg');
  svg.setAttribute('viewBox','0 0 24 24');
  svg.setAttribute('aria-hidden','true');
  const line = document.createElementNS(svg.namespaceURI,'path');
  line.setAttribute('d',paths[name]);
  if (name==='more') line.setAttribute('stroke-width','4');
  if (name==='run') line.setAttribute('fill','currentColor');
  svg.append(line);
  return svg;
}
document.querySelectorAll('[data-icon]').forEach(node=>node.prepend(icon(node.dataset.icon)));
const fileTypes = {
  py:['PY','gold'],sql:['DB','mint'],js:['JS','gold'],mjs:['JS','gold'],ts:['TS','blue'],
  tsx:['TSX','blue'],jsx:['JSX','blue'],css:['CSS','violet'],html:['<>','coral'],htm:['<>','coral'],
  cpp:['C++','blue'],cc:['C++','blue'],cxx:['C++','blue'],c:['C','blue'],cs:['C#','violet'],
  ex:['EX','violet'],exs:['EX','violet'],java:['JV','coral'],kt:['KT','violet'],rs:['RS','coral'],
  go:['GO','mint'],dart:['DT','blue'],json:['{}','gold'],md:['MD','mint']
};
function badge(path) {
  const type = ext(path);
  const [text,tone] = Object.hasOwn(fileTypes,type) ? fileTypes[type] : ['//','muted'];
  const mark = element('span',null,'badge '+tone);
  mark.dataset.type = text;
  mark.setAttribute('aria-hidden','true');
  return mark;
}
function actionRow(text, glyph, click, danger=false) {
  const row = button(text,click,'menuItem'+(danger?' danger':''));
  row.prepend(icon(glyph));
  return row;
}
function sectionHeading(title) {
  return element('h3',title);
}
function searchField(placeholder) {
  const input = field('',placeholder);
  input.type = 'search';
  const box = element('label',null,'searchBox');
  box.append(icon('search'),input);
  return {box,input};
}
function toggleRow(title, current, onChange) {
  const row = button(title,()=>{
    current = !current;
    row.setAttribute('aria-checked',String(current));
    onChange(current);
  },'toggle');
  row.setAttribute('role','switch');
  row.setAttribute('aria-checked',String(current));
  return row;
}
function library(items) {
  let pins = new Set(JSON.parse(localStorage.pinned || '[]'));
  const sort = $('sort'), filter = $('filter');
  sort.value = localStorage.projectOrder || 'recent';
  $('libraryTools').hidden = !items.length;
  const list = $('projects');
  function render() {
    const term = filter.value.trim().toLowerCase();
    const result = items.filter(p=>`${p.name} ${p.entry || ''}`.toLowerCase().includes(term));
    result.sort((a,b)=>sort.value==='name' ? a.name.localeCompare(b.name) :
      sort.value==='files' ? b.count-a.count : b.modified-a.modified);
    list.replaceChildren();
    if (!result.length) {
      const empty = element('div',null,'empty');
      empty.append(icon(items.length?'search':'code'),element('h2',items.length?'No projects found':'Create your first project'),
        element('p',items.length?'Try a project name or entry file.':'Start with a working example, a blank file or a copy of your own code.'));
      if (items.length) empty.append(button('Clear search',()=>{ filter.value=''; render(); }));
      else {
        const quick = element('div',null,'quick');
        for (const name of ['Python','Interactive website','Blank file']) {
          const starter = templates.find(item=>item[0]===name);
          const b = button(name,()=>createStarter(starter));
          b.prepend(badge(Object.keys(starter[2])[0]));
          quick.append(b);
        }
        empty.append(quick);
      }
      list.append(empty);
      return;
    }
    for (const pinned of [true,false]) {
      const group = result.filter(p=>pins.has(p.id)===pinned);
      if (!group.length) continue;
      const grid = element('div',null,'projectsGrid');
      list.append(sectionHeading(`${pinned?'Pinned':'Projects'} · ${group.length}`),grid);
      for (const p of group) {
        const row = element('article',null,'project');
        const open = button('',()=>load(p.id),'projectOpen');
        const details = element('div');
        const date = new Date(p.modified).toLocaleDateString(undefined,{month:'short',day:'numeric',year:'numeric'});
        details.append(element('b',p.name),element('code',p.entry || 'No run target'),
          element('span',`${p.count} ${p.count===1?'file':'files'} · ${date}`));
        open.append(badge(p.entry || ''),details);
        const pin = button('',()=>{
          if (pinned) pins.delete(p.id); else pins.add(p.id);
          localStorage.pinned = JSON.stringify([...pins]);
          render();
        },'ghost square pin');
        pin.setAttribute('aria-label',`${pinned?'Unpin':'Pin'} ${p.name}`);
        pin.setAttribute('aria-pressed',String(pinned));
        pin.append(icon('pin'));
        row.append(open,pin);
        grid.append(row);
      }
    }
  }
  filter.value = '';
  filter.oninput = render;
  sort.onchange = ()=>{ localStorage.projectOrder=sort.value; render(); };
  render();
}
function starters() {
  const {box,input} = searchField('Search languages and starters');
  const grid = element('div',null,'grid');
  const categories = element('nav',null,'categories');
  categories.setAttribute('aria-label','Starter categories');
  const groups = ['All','Web','Programs','Data','Blank'];
  let category = 'All';
  function render() {
    grid.replaceChildren();
    for (const tab of categories.children) tab.setAttribute('aria-pressed',String(tab.textContent===category));
    for (const starter of templates) {
      const [name,description,files] = starter;
      const path = Object.keys(files)[0];
      const group = name==='Blank file'?'Blank': ['SQLite','Field guide'].includes(name)?'Data':
        webEntry(path) || name==='Flutter' ? 'Web' : 'Programs';
      if (category!=='All' && category!==group) continue;
      if (!`${name} ${description} ${path}`.toLowerCase().includes(input.value.trim().toLowerCase())) continue;
      const b = card(name,description,()=>createStarter(starter));
      b.prepend(badge(path));
      grid.append(b);
    }
    if (!grid.children.length) grid.append(element('p','No starters match this search.'));
  }
  groups.forEach(name=>categories.append(button(name,()=>{ category=name; render(); })));
  input.oninput = render;
  render();
  sheet('Choose a starter',box,categories,grid);
}
function createStarter([name, description, files, target]) {
  const input = field(name, 'Project name'), path = field('main.txt', 'Filename');
  input.maxLength = 64;
  const blank = name==='Blank file';
  const create = () => {
    if (!input.value.trim()) return notice('Enter a project name.');
    if (blank && !path.value.trim()) return notice('Enter a filename.');
    const source = blank ? {[path.value.trim()]:''} : files;
    const entry = Object.keys(source)[0];
    load(host('save',{name:input.value.trim(),files:source,entry,active:entry,target}));
    closeSheet();
  };
  sheet('New project',element('p',description),sectionHeading('Project name'),input,
    ...(blank?[sectionHeading('Filename'),path]:[]),button('Create',create,'primary'),button('Choose another starter',starters,'ghost'));
  input.select();
}
