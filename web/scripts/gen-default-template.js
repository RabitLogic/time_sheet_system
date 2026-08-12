// 重新生成 web/public/default-template.js（内置默认模板数据）。
// 用法：在项目根目录执行  node web/scripts/gen-default-template.js
// 来源：《科沐恒外包人员工时.xlsx》（项目根目录）。
import * as XLSX from '../node_modules/xlsx-js-style/dist/xlsx.mjs'
import fs from 'node:fs'
import path from 'node:path'

const root = path.resolve(import.meta.dirname, '..', '..')
const src = path.join(root, '科沐恒外包人员工时.xlsx')
const out = path.join(root, 'web', 'public', 'default-template.js')

const wb = XLSX.readFile(src)
const ws = wb.Sheets[wb.SheetNames[0]]
const rows = XLSX.utils.sheet_to_json(ws, { header: 1 })
const json = JSON.stringify(rows)

if (json.includes('</script>') || json.includes('\u2028') || json.includes('\u2029')) {
  console.error('模板数据包含不安全字符，无法内联到 <script>')
  process.exit(1)
}

const content = `// 由《科沐恒外包人员工时.xlsx》自动解析生成的默认模板数据（勿手改）。
// 重新生成：node web/scripts/gen-default-template.js
// 与 parse.mbt 的 parse_template_rows 输入格式一致（sheet_to_json header:1 二维数组）。
globalThis.__tss_DEFAULT_TEMPLATE = ${JSON.stringify(json)};
`

fs.writeFileSync(out, content)
console.log(`已生成 ${out}（${content.length} 字节，${rows.length} 行）`)
