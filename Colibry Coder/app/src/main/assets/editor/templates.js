'use strict';
const website = {
  'public/index.html': `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Field notes</title>
  <link rel="stylesheet" href="style.css">
</head>
<body>
  <main>
    <img src="leaf.svg" alt="" width="68">
    <small>FIELD NOTES</small>
    <h1 id="name">Growing…</h1>
    <button>Next plant →</button>
  </main>
  <script type="module" src="app.js"></script>
</body>
</html>`,
  'public/style.css': `body {
  display: grid;
  min-height: 100vh;
  place-items: center;
  margin: 0;
  font: 20px system-ui;
  background: #e9f4df;
  color: #204334;
}
img, small { display: block; margin-bottom: 20px }
small { letter-spacing: 3px }
button {
  background: #204334;
  color: white;
  border: none;
  border-radius: 30px;
  padding: 14px 22px;
  font: inherit;
}`,
  'public/app.js': `import { show } from './ui/card.js';
const plants = await fetch('/data.json').then(r => r.json());
let index = 0;
show(plants[index]);
document.querySelector('button').onclick = () => {
  index = (index + 1) % plants.length;
  show(plants[index]);
};`,
  'public/ui/card.js': `export function show(name) {
  document.querySelector('#name').textContent = name;
  console.log('Showing', name);
}`,
  'public/leaf.svg': '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><path fill="#679657" d="M4 58Q2 6 59 4Q64 60 4 58"/><path stroke="#e9f4df" stroke-width="4" d="M2 62L42 22"/></svg>',
  'public/data.json': '["Mint", "Basil", "Rosemary"]'
};
const templates = [
  ['Interactive website', 'HTML · CSS · JS modules', website],
  ['Field guide', 'SQL → Python → Website', {
    ...website,
    'database/seed.sql': `CREATE TABLE IF NOT EXISTS plants (name TEXT PRIMARY KEY);
INSERT OR IGNORE INTO plants VALUES ('wild thyme'), ('sage'), ('parsley');`,
    'tools/prepare.py': `import json
from labels import title
with open("plants.json") as source:
    rows = json.load(source)
with open("public/data.json", "w") as out:
    json.dump([title(row["name"]) for row in rows], out)
print("Prepared", len(rows), "plants")`,
    'tools/labels.py': 'def title(text):\n    return text.title()\n',
    '.colibry/project.json': JSON.stringify({targets:{
      Seed:{entry:'database/seed.sql', database:'garden.sqlite'},
      Prepare:{entry:'tools/prepare.py', depends:['Query'], outputs:['public/data.json']},
      Query:{entry:'database/query.sql', database:'garden.sqlite', depends:['Seed'], json:'plants.json'},
      Website:{entry:'public/index.html', depends:['Prepare']}
    }}, null, 2),
    'database/query.sql':'SELECT name FROM plants ORDER BY name;'
  }, 'Website'],
  ['Python', 'CPython · local imports', {
    'main.py': 'from greetings import hello\n\nprint(hello("Colibry"))\n',
    'greetings.py': 'def hello(name):\n    return f"Hello, {name}!"\n'
  }],
  ['SQLite', 'Queries · results grid', {'query.sql': `CREATE TABLE IF NOT EXISTS notes (id INTEGER PRIMARY KEY, title TEXT);
INSERT INTO notes(title) VALUES ('First entry');
SELECT * FROM notes;`}],
  ['JavaScript', 'ES modules · console', {'main.js': `import { sum } from './math.js';\nconsole.log(sum(20, 22));`, 'math.js':'export const sum = (a, b) => a + b;'}],
  ['TypeScript', 'Typed modules', {'main.ts': `import { greet } from './hello';\nconsole.log(greet("world"));`, 'hello.ts':'export const greet = (name: string) => `Hello, ${name}!`;'}],
  ['React', 'TSX · state and styles', {
    'main.tsx': `import React from "react";
import { createRoot } from "react-dom/client";
import Counter from "./Counter";
import "./style.css";
createRoot(document.getElementById("root")!).render(<Counter />);`,
    'Counter.tsx':`import React, { useState } from "react";
export default function Counter() {
  const [n, set] = useState(0);
  return <button onClick={() => set(n + 1)}>Count · {n}</button>;
}`,
    'style.css':'button { margin: 24px; padding: 16px; border: 0; border-radius: 18px; background: peachpuff; font-size: 24px }'
  }],
  ['Next.js pages', 'Client preview · no SSR', {
    'pages/index.tsx': `import React from "react";
import Link from "next/link";
export default function Home() {
  return <main><h1>Home</h1><Link href="/about">About →</Link></main>;
}`,
    'pages/about.tsx': `import React from "react";
export default function About() {
  return <h1>Made on my phone</h1>;
}`
  }],
  ['NestJS controller', 'Local GET routes · no Node', {
    'app.controller.ts': `import { Controller, Get } from "@nestjs/common";
@Controller("api")
export class AppController {
  @Get("hello")
  hello() { return { message: "Hello from Coder" }; }
}`
  }],
  ['Garden API', 'React + NestJS controller preview', {
    'main.tsx': `import React, { useState } from "react";
import { createRoot } from "react-dom/client";

function Garden() {
  const [name, setName] = useState("What’s growing?");
  async function next() {
    const response = await fetch("/api/plant");
    const plant = await response.json();
    setName(plant.name);
  }
  return <main><h1>{name}</h1><button onClick={next}>Pick a plant</button></main>;
}
createRoot(document.getElementById("root")!).render(<Garden />);`,
    'api/garden.controller.ts': `import { Controller, Get } from "@nestjs/common";
import { plants } from "./plants";

@Controller("api")
export class GardenController {
  private index = 0;
  @Get("plant")
  plant() { return { name: plants[this.index++ % plants.length] }; }
}`,
    'api/plants.ts': `export const plants = ["Basil", "Mint", "Rosemary"];`,
    '.colibry/project.json': JSON.stringify({targets:{
      Garden:{entry:'main.tsx',controllers:['api/garden.controller.ts']}
    }}, null, 2)
  }, 'Garden'],
  ['C', 'Clang · WASI', {'main.c':'#include <stdio.h>\nint main(void) {\n  puts("Hello, C!");\n  return 0;\n}\n'}],
  ['C++', 'Clang · local headers', {'main.cpp':'#include <iostream>\n#include "message.h"\nint main() {\n  std::cout << message() << "\\n";\n}\n','message.h':'#pragma once\ninline const char* message() { return "Hello, C++!"; }\n'}],
  ['Java', 'javac · TeaVM', {'Main.java':'public class Main {\n  public static void main(String[] args) {\n    System.out.println("Hello, Java!");\n  }\n}\n'}],
  ['Kotlin', 'K2 · Wasm', {'Main.kt':'fun main() {\n    println("Hello, Kotlin!")\n}\n'}],
  ['C# / .NET', 'Roslyn · console', {'Program.cs':'using System;\nConsole.WriteLine("Hello, C#!");\n'}],
  ['Elixir', 'AtomVM · scripts', {'main.exs':'IO.puts("Hello, Elixir!")\nEnum.sum(1..10)\n'}],
  ['Dart', 'Dart web · console', {'main.dart':`void main() {\n  print('Hello, Dart!');\n}\n`}],
  ['Flutter', 'Web widget preview', {'lib/main.dart':`import 'package:flutter/material.dart';
void main() {
  runApp(const MaterialApp(
    home: Scaffold(body: Center(child: Text('Hello, Flutter!'))),
  ));
}`}],
  ['Go', 'GopherJS · main package', {'main.go':'package main\nimport "fmt"\n\nfunc main() {\n    fmt.Println("Hello, Go!")\n}\n'}],
  ['Rust', 'Miri · local modules', {'main.rs':'mod messages;\nfn main() {\n    println!("{}", messages::hello());\n}\n',
    'messages.rs':`pub fn hello() -> &'static str { "Hello, Rust!" }\n`}],
  ['Blank file', 'Choose any filename', {'untitled.txt':''}]
];
