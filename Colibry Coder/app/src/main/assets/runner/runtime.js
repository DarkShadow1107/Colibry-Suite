'use strict';
function decode(data) {
  return typeof data === 'string' ? new TextEncoder().encode(data) : Uint8Array.from(atob(data.base64),c=>c.charCodeAt(0));
}
function binaryFile(data) {
  let text = '';
  for (let i=0;i<data.length;i+=16384) text+=String.fromCharCode(...data.subarray(i,i+16384));
  return {base64:btoa(text)};
}
let sqlEngine;
async function sqlite({source,files,task,changes,path}) {
  if (!sqlEngine) {
    await script('sql.js/dist/sql-wasm.js');
    sqlEngine = await initSqlJs({locateFile:name=>tools('sql.js/dist/'+name)});
  }
  const dbPath = task.database || path.replace(/\.sql$/i,'.sqlite');
  const db = new sqlEngine.Database(files[dbPath] ? decode(files[dbPath]) : undefined);
  try {
    const last = [];
    for (const statement of db.iterateStatements(source)) {
      const columns = statement.getColumnNames();
      const table = document.createElement('table');
      if (columns.length) {
        last.length = 0;
        const row = table.insertRow();
        columns.forEach(c=>row.appendChild(document.createElement('th')).textContent=c);
      }
      while (statement.step()) {
        if (last.length >= 10000) throw Error('Limit this query to 10,000 rows.');
        last.push(statement.getAsObject());
        if (last.length <= 200) {
          const row = table.insertRow();
          statement.get().forEach(v=>{
            const cell = row.insertCell();
            if (v == null) cell.className = 'null';
            cell.textContent = String(v ?? 'NULL').slice(0,2048);
          });
        }
      }
      if (columns.length) {
        const grid = document.createElement('div');
        grid.className = 'resultGrid';
        grid.tabIndex = 0;
        grid.setAttribute('role','region');
        grid.setAttribute('aria-label',`Query result · ${last.length} rows`);
        grid.append(table);
        output.append(grid);
        write(`${last.length} rows${last.length>200 ? ' · first 200 shown' : ''}`);
      }
    }
    if (task.json) changes[task.json] = JSON.stringify(last,null,2);
    if (task.csv) {
      const quote = value => '"' + String(value ?? '').replaceAll('"','""') + '"';
      changes[task.csv] = [Object.keys(last[0] || {}),...last.map(v=>Object.values(v))].map(row=>row.map(quote).join(',')).join('\n');
    }
    const data = db.export();
    if (data.length>8388608) throw Error('Database exceeds the project limit.');
    const file = binaryFile(data);
    if (file.base64 !== files[dbPath]?.base64) changes[dbPath] = file;
    write(`SQLite · ${dbPath}`);
  } finally { db.close(); }
}
async function python({files,path,input,task,changes}) {
  stage('Running · Loading Python');
  if (!window.loadPyodide) await script('pyodide/pyodide.js');
  const lines = input.split(/\r?\n/);
  const py = await loadPyodide({indexURL:tools('pyodide/'),stdout:s=>write(s),stderr:s=>write(s,true),stdin:()=>lines.shift()});
  const fs = py.FS;
  fs.mkdirTree('/project');
  fs.chdir('/project');
  for (const [name,data] of Object.entries(files)) {
    if (name.startsWith('/') || name.split('/').includes('..')) throw Error('Invalid project path.');
    try {
      if (folder(name)) fs.mkdirTree('/project/'+folder(name).slice(0,-1));
      fs.writeFile('/project/'+name,decode(data));
    } catch (e) { throw Error(`Unable to stage ${name} · ${e.message || e.errno}`); }
  }
  py.globals.set('_entry',path);
  stage('Running '+path);
  await py.runPythonAsync(`import os, sys, runpy
sys.path[:0] = [os.path.abspath(os.path.dirname(_entry)), os.getcwd()]
sys.argv = [_entry]
runpy.run_path(_entry, run_name="__main__")
None`);
  for (const name of task.outputs || []) {
    if (!name || name.startsWith('/') || name.split('/').includes('..')) throw Error('Invalid output path.');
    const data = fs.readFile('/project/' + name);
    if (data.length>8388608) throw Error('Output exceeds the project limit.');
    try { changes[name]=new TextDecoder('utf-8',{fatal:true}).decode(data); }
    catch { changes[name]=binaryFile(data); }
  }
}

// Clang's browser driver accepts a single translation unit. Resolve quoted project
// headers and support explicitly listed unity sources, retaining diagnostic paths.
function unity(files,path,sources=[]) {
  const once = new Set();
  let budget = 2*1024*1024;
  function expand(name,depth) {
    if (once.has(name)) return '';
    const text = files[name];
    if (typeof text!=='string') throw Error(`Missing source: ${name}`);
    budget -= text.length;
    if (depth>48 || budget<0) throw Error('Include cycle or expanded source too large.');
    if (/^\s*#pragma\s+once\b/m.test(text)) once.add(name);
    return `#line 1 ${JSON.stringify(name)}\n` + text.replace(/^[ \t]*#\s*include\s*"([^"]+)".*$/gm,(_,relative,index)=>{
      const file = decodeURIComponent(new URL(relative,'https://project.invalid/'+folder(name)).pathname.slice(1));
      return expand(file,depth+1)+`\n#line ${text.slice(0,index).split('\n').length+1} ${JSON.stringify(name)}`;
    });
  }
  return [path,...sources].map(name=>expand(name,0)).join('\n');
}
async function rust(path,files,input,execute) {
  const worker = new Worker('/_run/rust.js',{type:'module'});
  try {
    return await new Promise((resolve,reject)=>{
      worker.onerror=e=>reject(Error(e.message || 'Rust worker failed to start.'));
      worker.onmessage=event=>event.data.ready ? execute() : resolve(event.data);
      const sources = Object.entries(files).filter(([name,data])=>name.endsWith('.rs') && typeof data==='string');
      worker.postMessage({path,files:Object.fromEntries(sources),input});
    });
  } finally { worker.terminate(); }
}
function report(result, path) {
  if (Number.isInteger(result.exitCode)) exitCode = result.exitCode;
  if (result.output) write(result.output, !result.stdout && !!result.stderr);
  else {
    if (result.stdout) write(result.stdout);
    if (result.stderr) write(result.stderr,true);
  }
  const errors = Array.isArray(result.errors) ? result.errors : [result.errors];
  for (const error of errors.filter(Boolean)) {
    const line = Number(error.line ?? error.lineNumber);
    const prefix = Number.isInteger(line) && line > 0 ? `${path}:${line}: ` : '';
    const message = error.message || stringify(error);
    if (message !== result.output && message !== result.stderr) write(prefix + message,true);
  }
  if (result.error || result.trap || result.success===false || result.ok===false || result.exitCode ||
      (result.exitCode == null && result.success == null && errors.some(Boolean)))
    throw Error(result.error || result.trap || `Program failed${result.exitCode ? ' · exit '+result.exitCode : ''}`);
}
const languages = {c:'C',cc:'C++',cpp:'C++',cxx:'C++',java:'Java',kt:'Kotlin',cs:'C#',
  go:'Go',rs:'Rust',dart:'Dart',ex:'Elixir',exs:'Elixir'};
async function compiled(context) {
  const {path,ext} = context;
  const language = languages[ext] || ext;
  const start = performance.now();
  let ready, detail;
  stage(`Loading ${language} tools · ${path}`);
  function execute() {
    ready = performance.now();
    stage(`Compiling and running ${language} · ${path}`);
  }
  function timing(result) {
    if (Number.isFinite(result.compileMs)) detail = `Compile ${Math.round(result.compileMs)} ms` +
      (Number.isFinite(result.generateMs) ? ` · Wasm ${Math.round(result.generateMs)} ms` : '') +
      (Number.isFinite(result.runMs) ? ` · Run ${Math.round(result.runMs)} ms` : '');
  }
  function finish(result) {
    timing(result);
    report(result,path);
  }
  try { await runCompiler(context,execute,timing,finish); }
  finally {
    flush();
    const end = performance.now();
    const elapsed = ready == null ? `Total ${Math.round(end-start)} ms` :
      `Load ${Math.round(ready-start)} ms · Task ${Math.round(end-ready)} ms`;
    send('timing',detail || elapsed);
  }
}
async function runCompiler({files,path,ext,source,input,task,standard},execute,timing,finish) {
  const base = name=>tools(name+'/');
  switch (ext) {
    case 'c': case 'cc': case 'cpp': case 'cxx': {
      stage('Loading Clang · '+path);
      await script('clang-wasm/dist/clang-wasm.global.js');
      const std = task.std === undefined ? standard || undefined : task.std;
      let progress = 0;
      const cc = await clangWasm.createCompiler(ext==='c'?'c':'cpp',{
        baseUrl:base('clang-wasm/assets'),...(std === undefined ? {} : {std}),
        onProgress(value) {
          const step = Math.floor(value*10);
          if (step > progress) { progress=step; stage(`Loading Clang · ${step*10}%`); }
        }
      });
      try {
        execute();
        const mounted = Object.entries(files).map(([name,data])=>({path:'/'+name,contents:decode(data)}));
        const result = await cc.run(unity(files,path,task.sources),input,{files:mounted});
        timing(result);
        if (result.exitCode == null) {
          for (const message of result.errors || []) write(message,true);
          throw Error('Compilation failed.');
        }
        exitCode = result.exitCode;
        // Clang's combined stream preserves the order of interleaved writes.
        if (result.output) write(result.output, !result.stdout && !!result.stderr);
        if (result.exitCode !== 0) throw Error(`Program exited with code ${exitCode}.`);
      }
      finally { cc.dispose(); }
      break;
    }
    case 'java': {
      await script('java-wasm/dist/java-wasm.iife.js');
      const java = await JavaWasm.createRuntime({baseUrl:base('java-wasm/dist'),
        onProgress:({stage:phase,detail})=>stage(`Java · ${phase} ${detail || ''}`)});
      execute();
      try { finish(await java.run(source,{input,mainClass:task.mainClass || path.split('/').pop().replace(/\.java$/i,'')})); }
      finally { java.destroy(); }
      break;
    }
    case 'kt': {
      await script('kotlin-wasm/dist/kotlin-wasm.global.js');
      const kotlin = await kotlinWasm.createCompiler({baseUrl:base('kotlin-wasm/assets')});
      execute();
      try { finish(await kotlin.run(source,input)); }
      finally { kotlin.dispose(); }
      break;
    }
    case 'go':
      await script('go2js/build/go2js.js');
      execute();
      captureConsole();
      (0,eval)(await go2js.compile(source,base('go2js/build')));
      break;
    case 'cs': {
      await script('blazor-wasm/blazor-wasm.js');
      const dotnet = BlazorRunner.create({baseUrl:base('blazor-wasm'),root:rootElement});
      await dotnet.ready();
      execute();
      finish(await dotnet.run(source,input));
      break;
    }
    case 'rs':
      finish(await rust(path,files,input,execute));
      break;
    case 'ex': case 'exs': {
      const {Popcorn} = await import(tools('browser-elixir/public/wasm/popcorn.js'));
      const vm = await Popcorn.init({bundlePath:tools('browser-elixir/runtime/wasm/bundle.avm'),
        onStdout:s=>write(s),onStderr:s=>write(s,true)});
      execute();
      const result = await vm.call(['eval_elixir',source],{timeoutMs:20000});
      write(stringify(result.data));
      break;
    }
    case 'dart': {
      await script('dart-wasm/dist/dart-wasm.iife.js');
      const flutter = source.includes('package:flutter/') || task.engine==='flutter';
      const pad = await DartWasm.createDartpad({engine:flutter?'flutter':'dart',baseUrl:base('dart-wasm/dist'),
        container:flutter?rootElement:undefined,onConsole:e=>write(e.message),onError:e=>write(e.message,true)});
      for (const name of Object.keys(files)) if (name!==path && name.endsWith('.dart')) await pad.writeFile(name,files[name]);
      execute();
      const result = await pad.run(source,{file:path});
      if (result.log) write(result.log,true);
      break;
    }
    default: throw Error('Choose a supported entry file.');
  }
}
