'use strict';
function captureConsole() {
  for (const name of ['log','info','warn','error']) {
    const original = console[name].bind(console);
    console[name] = (...args) => {
      write(args.map(stringify).join(' '),name==='error');
      original(...args);
    };
  }
}
function relative(specifier, parent) {
  const url = new URL(specifier, location.origin + '/' + folder(parent));
  if (url.origin !== location.origin) throw Error('Only local imports are available.');
  return decodeURIComponent(url.pathname.slice(1));
}
function resolveModule(files,base) {
  for (const suffix of ['', '.ts','.tsx','.js','.jsx','.mjs','.json','/index.ts','/index.tsx','/index.js','/index.jsx'])
    if (typeof files[base+suffix] === 'string') return base+suffix;
  throw Error(`Missing local module: ${base}`);
}
function diagnostics(errors) {
  const failures = errors.filter(d=>d.category===ts.DiagnosticCategory.Error);
  if (!failures.length) return;
  for (const error of failures.slice(0,20)) {
    const position = error.file?.getLineAndCharacterOfPosition(error.start || 0);
    const path = error.file?.fileName.replace(/^\//,'') || '';
    const line = (position?.line || 0)+1;
    const message = ts.flattenDiagnosticMessageText(error.messageText,'\n');
    write(`${path}:${line}: ${message}`,true);
    if (path) console.error(`coder:${path}:${line}: ${message}`);
  }
  throw Error('Check the TypeScript diagnostics above.');
}

// Type checking is explicit so projects without declaration files can still run.
async function checkTypes(files,entry) {
  await script('typescript/lib/typescript.js');
  const sources = new Map(Object.entries(files).filter(([,text])=>typeof text==='string')
    .map(([path,text])=>['/'+path,text]));
  const seen = new Set();
  async function lib(name) {
    if (seen.has(name)) return;
    seen.add(name);
    const file = `lib.${name}.d.ts`;
    const response = await fetch(tools('typescript/lib/'+file));
    if (!response.ok) throw Error(`Missing declaration library: ${file}`);
    const text = await response.text();
    sources.set('/_lib/'+file, text);
    await Promise.all(ts.preProcessFile(text).libReferenceDirectives.map(ref=>lib(ref.fileName)));
  }
  await lib('es2020.full');
  const options = {noEmit:true, strict:true, skipLibCheck:true, esModuleInterop:true,
    experimentalDecorators:true, jsx:ts.JsxEmit.React, target:ts.ScriptTarget.ES2020,
    module:ts.ModuleKind.CommonJS, moduleResolution:ts.ModuleResolutionKind.Node10,
    baseUrl:'/', paths:{'*':['vendor/*']}, types:[]};
  const host = {
    getSourceFile(name,language) {
      if (sources.has(name)) return ts.createSourceFile(name,sources.get(name),language);
    },
    getDefaultLibFileName:()=> '/_lib/lib.es2020.full.d.ts',
    getCurrentDirectory:()=> '/', getCanonicalFileName:name=>name,
    fileExists:name=>sources.has(name), readFile:name=>sources.get(name),
    useCaseSensitiveFileNames:()=>true, getNewLine:()=>'\n',
    writeFile:()=>{throw Error('Type checking cannot write files.');}
  };
  const declarations = Object.keys(files).filter(p=>p.endsWith('.d.ts')).map(p=>'/'+p);
  const program = ts.createProgram(['/'+entry,...declarations],options,host);
  diagnostics(ts.getPreEmitDiagnostics(program));
  write('No TypeScript errors.');
}

// Use the real Nest controller and request mapping decorators. No http listener,
// DI container or platform-express is installed in the browser.
async function controllerPreview() {
  await script('reflect-metadata/Reflect.js');
  const sources = Object.create(null);
  await Promise.all(['constants','utils/shared.utils','enums/request-method.enum',
    'decorators/core/controller.decorator','decorators/http/request-mapping.decorator'].map(async name=>{
    const response=await fetch(tools('common/'+name+'.js'));
    if (!response.ok) throw Error('Missing NestJS dependency: '+name);
    sources[name]=await response.text();
  }));
  const cache=new Map();
  function load(name) {
    if (cache.has(name)) return cache.get(name);
    if (!sources[name]) throw Error('Unsupported NestJS dependency: '+name);
    const exports={};
    cache.set(name,exports);
    new Function('exports','require',sources[name])(exports,spec=>load(relative(spec,name)));
    return exports;
  }
  return {...load('decorators/core/controller.decorator'),...load('decorators/http/request-mapping.decorator')};
}
function registerControllers(modules) {
  const endpoints = new Map();
  for (const Controller of modules.flatMap(m=>Object.values(m))) {
    if (typeof Controller!=='function' || !Reflect.hasMetadata('path',Controller)) continue;
    const instance=new Controller();
    for (const key of Object.getOwnPropertyNames(Controller.prototype)) {
      const method=instance[key];
      if (typeof method!=='function' || Reflect.getMetadata('method',method)!==0) continue;
      const path='/'+[Reflect.getMetadata('path',Controller),Reflect.getMetadata('path',method)]
        .join('/').split('/').filter(Boolean).join('/');
      endpoints.set(path,async()=>method.call(instance));
    }
  }
  if (!endpoints.size) throw Error('Export a @Controller class with a @Get method.');
  return endpoints;
}

async function webProgram({files,path,ext,input,task}) {
  function stylesheet(name) {
    const node = document.createElement(browserSession ? 'link' : 'style');
    if (browserSession) {
      node.rel = 'stylesheet';
      node.href = '/' + name.split('/').map(encodeURIComponent).join('/');
    } else node.textContent = files[name];
    document.head.append(node);
  }
  if (ext === 'css') {
    // A standalone sheet needs markup to style. Never interpolate project text into HTML.
    stylesheet(path);
    rootElement.innerHTML = `<main class="container"><article class="card">
      <h1>Style preview</h1><p>Body text with <strong>bold</strong>, <em>italics</em> and a <a href="#sample">link</a>.</p>
      <ul><li>First item</li><li>Second item</li></ul>
      <label id="sample">Name <input placeholder="Your name"></label> <button class="primary">Continue</button>
      </article></main>`;
    return;
  }
  const components = ['jsx','tsx'].includes(ext);
  const pages = /^(pages\/|app\/.*page\.)/.test(path);
  const controllers = task.controllers || (path.endsWith('.controller.ts') ? [path] : []);
  await script('typescript/lib/typescript.js');
  const libraries = new Map();
  if (components) {
    await script('react/umd/react.production.min.js');
    await script('react-dom/umd/react-dom.production.min.js');
    libraries.set('react',React);
    libraries.set('react-dom',ReactDOM);
    libraries.set('react-dom/client',ReactDOM);
  }
  if (controllers.length) libraries.set('@nestjs/common',await controllerPreview());
  const options = {
    module:ts.ModuleKind.CommonJS, target:ts.ScriptTarget.ES2020, esModuleInterop:true,
    experimentalDecorators:true, jsx:ts.JsxEmit.React, allowJs:true, inlineSources:true, inlineSourceMap:true
  };
  const cache = new Map();
  function load(name, asyncEntry=false) {
    if (cache.has(name)) return cache.get(name).exports;
    const module = {exports:{}};
    cache.set(name,module);
    if (name.endsWith('.css')) {
      stylesheet(name);
    } else if (name.endsWith('.json')) module.exports=JSON.parse(files[name]);
    else {
      // The .mjs suffix forces ES output in TypeScript even with CommonJS selected.
      // Keep the original module path for resolution and source labels.
      const code=ts.transpileModule(files[name],{fileName:name.replace(/\.mjs$/i,'.js'),compilerOptions:options,reportDiagnostics:true});
      diagnostics(code.diagnostics);
      function require(spec) {
        if (libraries.has(spec)) return libraries.get(spec);
        const base=spec.startsWith('.') || spec.startsWith('/') ? relative(spec,name) : `vendor/${spec}`;
        return load(resolveModule(files,base));
      }
      const label = name.split('/').map(encodeURIComponent).join('/');
      const Factory = asyncEntry ? (async function(){}).constructor : Function;
      const execute = new Factory('exports','module','require',code.outputText+`\n//# sourceURL=${location.origin}/${label}`);
      const result = execute(module.exports,module,require);
      if (asyncEntry) return result;
    }
    return module.exports;
  }
  globalThis.stdin=input;
  captureConsole();
  const endpoints=controllers.length ? registerControllers(controllers.map(load)) : new Map();
  const nativeFetch=window.fetch.bind(window);
  window.fetch=async (resource,init)=>{
    const req=new Request(resource,init);
    const url=new URL(req.url);
    if (url.origin!==location.origin || url.pathname.startsWith('/_tools/')) return nativeFetch(req);
    if (req.method!=='GET') return new Response(null,{status:405});
    if (endpoints.has(url.pathname)) {
      const value=await endpoints.get(url.pathname)();
      return new Response(JSON.stringify(value),{headers:{'Content-Type':'application/json'}});
    }
    const key=decodeURIComponent(url.pathname.replace(/^\/_run\//,'/').slice(1));
    if (Object.hasOwn(files,key)) return new Response(decode(files[key]));
    return new Response(null,{status:404});
  };
  if (controllers.includes(path)) {
    for (const [url, handler] of endpoints) {
      const b=document.createElement('button');
      b.textContent='GET '+url;
      b.onclick=async()=>write(stringify(await handler()));
      rootElement.append(b);
    }
    write('Select a route to call the controller locally.');
    return;
  }
  if (pages && components) {
    const root=ReactDOM.createRoot(rootElement);
    const render=name=>{
      const Page=load(name).default;
      if (!Page) throw Error('Export a default page component.');
      root.render(React.createElement(Page));
    };
    const push=href=>{
      const part=href.replace(/^\/|\/$/g,'');
      const route=path.startsWith('app/') ? 'app/'+(part?part+'/':'')+'page' : 'pages/'+(part||'index');
      render(resolveModule(files,route));
    };
    libraries.set('next/link',({href,children,...rest})=>React.createElement('a',{
      ...rest,href,onClick:e=>{e.preventDefault();push(href);}
    },children));
    libraries.set('next/navigation',{useRouter:()=>({push})});
    render(path);
  } else await load(path,true);
}
