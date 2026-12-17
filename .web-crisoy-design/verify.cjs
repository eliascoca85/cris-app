const fs = require('node:fs');
const path = require('node:path');
const repo = 'C:/Users/serte/OneDrive/Escritorio/ruben/crisoy';
const ts = require(path.join(repo, 'node_modules/typescript'));
const files = ['components/marco.tsx','components/ui.tsx','app/panel/page.tsx','app/login/page.tsx'];
function contract(text, name) {
  const ast = ts.createSourceFile(name, text, ts.ScriptTarget.Latest, true, ts.ScriptKind.TSX);
  const result = [];
  const printer = ts.createPrinter({removeComments: true});
  function visit(node) {
    if (ts.isCallExpression(node)) {
      const name = node.expression.getText(ast);
      if (/^(api|use[A-Z]|location\.|set[A-Z]|avisos\.)/.test(name)) {
        result.push(printer.printNode(ts.EmitHint.Unspecified, node, ast));
      }
    }
    if (ts.isJsxAttribute(node) && /^(on[A-Z]|href|disabled|required|value|checked|type|autoComplete|name)$/.test(node.name.text)) {
      result.push(printer.printNode(ts.EmitHint.Unspecified, node, ast));
    }
    ts.forEachChild(node, visit);
  }
  visit(ast);
  return result;
}
for (const file of files) {
  const before = fs.readFileSync(path.join(__dirname, '.original', file), 'utf8');
  const after = fs.readFileSync(path.join(__dirname, file), 'utf8');
  const a = contract(before, file), b = contract(after, file);
  if (JSON.stringify(a) !== JSON.stringify(b)) {
    for (let i=0; i<Math.max(a.length,b.length);i++) if(a[i]!==b[i]) console.error({file,index:i,before:a[i],after:b[i]});
    process.exitCode = 1;
  } else console.log(`${file}: ${a.length} expresiones de datos, estado y controles intactas`);
  const transpile = ts.transpileModule(after, {fileName:file, reportDiagnostics:true, compilerOptions:{jsx:ts.JsxEmit.ReactJSX, target:ts.ScriptTarget.ES2020}});
  if(transpile.diagnostics?.length) { console.error(transpile.diagnostics); process.exitCode=1; }
}
