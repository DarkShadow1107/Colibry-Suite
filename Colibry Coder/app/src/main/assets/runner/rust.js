// Module worker. All file descriptors belong to this invocation's in-memory WASI filesystem.
import {WASI, File, Directory, PreopenDirectory, OpenFile, ConsoleStdout}
  from '/_tools/browser_wasi_shim/dist/index.js';

async function unpack(path) {
  const response = await fetch('/_tools/wasm-rustc/' + path);
  if (!response.ok) throw Error(`Missing Rust asset: ${path}`);
  const stream = response.body.pipeThrough(new DecompressionStream('gzip'));
  return new Uint8Array(await new Response(stream).arrayBuffer());
}

function directory(files) {
  const root = new Map();
  for (const [path, content] of files) {
    const parts = path.split('/');
    const leaf = parts.pop();
    let parent = root;
    for (const part of parts) {
      if (!parent.has(part)) parent.set(part, new Map());
      parent = parent.get(part);
    }
    parent.set(leaf, new File(content));
  }
  function materialize(tree) {
    for (const [key, child] of tree) {
      if (child instanceof Map) tree.set(key, new Directory(materialize(child)));
    }
    return tree;
  }
  return materialize(root);
}

async function interpret({path, files, input}) {
  const libs = await (await fetch('/_tools/wasm-rustc/libraries.json')).json();
  if (!libs.length) throw Error('Empty Rust sysroot');
  const sysroot = new Map();
  // Overlap two local streams without inflating the entire sysroot at once.
  for (let i=0; i<libs.length; i+=2) {
    const pair = libs.slice(i,i+2);
    const bytes = await Promise.all(pair.map(unpack));
    pair.forEach((lib,index)=>sysroot.set(lib.slice(0,-3),bytes[index]));
  }
  const encoder = new TextEncoder();
  const sources = Object.entries(files).map(([name, text]) => [name, encoder.encode(text)]);
  const result = {stdout:'', stderr:''};
  function sink(key) {
    const decoder = new TextDecoder();
    return new ConsoleStdout(chunk => {
      const available = 64000 - result[key].length;
      if (available > 0) result[key] += decoder.decode(chunk.subarray(0, available), {stream:true});
    });
  }
  const descriptors = [
    new OpenFile(new File(encoder.encode(input))), sink('stdout'), sink('stderr'),
    new PreopenDirectory('/sysroot', directory(sysroot)),
    new PreopenDirectory('/tmp', new Map()),
    new PreopenDirectory('/', directory(sources))
  ];
  // The target describes Miri's emulated machine. Only WebAssembly runs on the device.
  const wasi = new WASI(['miri', '--edition=2021', '--sysroot', '/sysroot',
    '--target=x86_64-unknown-linux-gnu', '--color=never', '-Zmiri-ignore-leaks',
    '-Zmiri-disable-isolation', './' + path], [], descriptors, {debug:false});
  const image = await unpack('bin/miri.opt.1718474653.wasm.gz');
  const {instance} = await WebAssembly.instantiate(image, {wasi_snapshot_preview1:wasi.wasiImport});
  self.postMessage({ready:true});
  try { result.exitCode = wasi.start(instance); }
  catch (error) { result.trap = error.message; }
  return result;
}

self.onmessage = async event => {
  try { self.postMessage(await interpret(event.data)); }
  catch (error) { self.postMessage({error:String(error)}); }
};
