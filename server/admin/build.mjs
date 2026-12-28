// Builds the dashboard: ui/app.jsx + ui/app.css -> public/admin/app.js + app.css. Both are committed, so putting the
// Worker online needs no build. Run after changing ui/: npm install, npm run build.
// KIPPLE_NODE_MODULES: another project's node_modules to build with, instead of installing the packages here.
import { createRequire } from "node:module";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const modules = process.env.KIPPLE_NODE_MODULES || join(here, "node_modules");
const require = createRequire(join(modules, "x.js"));
const load = (name) => import(pathToFileURL(require.resolve(name)).href);

const esbuild = await load("esbuild");
await (esbuild.build ?? esbuild.default.build)({
  entryPoints: [join(here, "ui/app.jsx")], outfile: join(here, "public/admin/app.js"), bundle: true, minify: true, format: "iife", jsx: "automatic", target: "es2022",
  define: { "process.env.NODE_ENV": '"production"' }, nodePaths: [modules], legalComments: "none", logLevel: "warning",
});

const tailwind = await load("@tailwindcss/node"), { Scanner } = await load("@tailwindcss/oxide");
const compiler = await tailwind.compile(readFileSync(join(here, "ui/app.css"), "utf8"), { base: modules, onDependency() {} });
const scanner = new Scanner({ sources: [{ base: join(here, "ui"), pattern: "**/*.jsx", negated: false }] });
const css = tailwind.optimize(compiler.build(scanner.scan()), { minify: true }).code;
mkdirSync(join(here, "public/admin"), { recursive: true });
writeFileSync(join(here, "public/admin/app.css"), css);
console.log(`app.js ${Math.round(readFileSync(join(here, "public/admin/app.js")).length / 1024)} KB, app.css ${Math.round(css.length / 1024)} KB`);
