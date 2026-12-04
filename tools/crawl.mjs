// 抓取氚云帮助中心"配置类"文档并转换为 Markdown
import { load } from "cheerio";
import TurndownService from "turndown";
import fs from "node:fs";
import path from "node:path";

const BASE = "https://help.h3yun.com/";
const OUT = path.resolve(process.argv[2] || "./docs-h3yun");

const td = new TurndownService({ headingStyle: "atx", codeBlockStyle: "fenced", bulletListMarker: "-" });
td.addRule("img", {
  filter: "img",
  replacement: (content, node) => {
    const src = node.getAttribute("src") || "";
    if (!src) return "";
    if (/\.(gif|png|jpg|jpeg|webp)$/i.test(src)) return "";
    return `\n[图片](${src})\n`;
  },
});

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function getHtml(url, retries = 3) {
  for (let i = 0; i < retries; i++) {
    try {
      const r = await fetch(url, { headers: { "user-agent": "Mozilla/5.0 (docs-learning)" } });
      if (r.ok) return await r.text();
      if (r.status === 404) return null;
    } catch (e) {}
    await sleep(600 * (i + 1));
  }
  return null;
}

// ---------- 1. 解析导航 ----------
const seedHtml = await getHtml(BASE + "254817959/");
if (!seedHtml) throw new Error("无法获取种子页面");

const navStart = seedHtml.indexOf("md-nav md-nav--primary");
const navEnd = seedHtml.indexOf('<div class="md-content"');
const navHtml = seedHtml.slice(navStart, navEnd);
const $nav = load("<html><body><ul>" + navHtml + "</ul></body></html>");

// tab 列表(帮助文档 / 实践指南 ...):从 md-tabs 解析
const tabsStart = seedHtml.indexOf('class="md-tabs"');
const tabsEnd = seedHtml.indexOf("</nav>", tabsStart);
const tabsHtml = tabsStart >= 0 ? seedHtml.slice(tabsStart, tabsEnd) : "";
const $tabs = load("<html><body>" + tabsHtml + "</body></html>");
const tabs = [];
$tabs("a.md-tabs__link").each((_, a) => {
  const t = $tabs(a).text().replace(/\s+/g, " ").trim();
  const href = $tabs(a).attr("href") || "";
  if (t) tabs.push({ t, href });
});

const entries = [];
$nav("li.md-nav__item > a.md-nav__link").each((_, a) => {
  const $a = $nav(a);
  const $li = $a.parent();
  const title = $a.find(".md-ellipsis").text().replace(/\s+/g, " ").trim() || $a.text().replace(/\s+/g, " ").trim();
  const href = $a.attr("href") || "";
  if (!title || !href || href.startsWith("#")) return;

  // 祖先 li 链(从内到外) -> 反转
  const chain = [];
  $li.parents("li.md-nav__item").each((__, pli) => {
    const $pli = $nav(pli);
    let $pa = $pli.children("a.md-nav__link, label.md-nav__link").first();
    if (!$pa.length) $pa = $pli.children(".md-nav__link-wrapper").find("a.md-nav__link, label.md-nav__link").first();
    const pt = $pa.find(".md-ellipsis").text().replace(/\s+/g, " ").trim() || $pa.text().replace(/\s+/g, " ").trim();
    if (pt) chain.push(pt);
  });
  chain.reverse();
  chain.push(title);
  entries.push({ title, href, chain });
});

// ---------- 2. 解析 URL + 过滤配置类 ----------
const tabMap = new Map(tabs.map((t) => [t.t, t.href]));
const resolved = [];
for (const e of entries) {
  let url;
  try {
    url = new URL(e.href, BASE + "254817959/").href;
  } catch {
    continue;
  }
  if (!/^https:\/\/help\.h3yun\.com\/\d+\/$/.test(url)) continue;
  resolved.push({ url, title: e.title, pathTitles: e.chain });
}

// 只保留配置类章节
const TOP_KEEP = ["氚云简介", "新手入门指南", "用户使用手册", "应用搭建手册", "系统管理手册", "实践指南"];
const dropTop = ["开发者手册", "解决方案", "更新动态"];
const keep = resolved.filter((r) => {
  const t0 = r.pathTitles[0] === "帮助文档" ? (r.pathTitles[1] || "") : (r.pathTitles[0] || "");
  if (dropTop.includes(t0)) return false;
  return TOP_KEEP.includes(t0);
});

const seen = new Set();
const pages = [];
for (const p of keep) {
  if (seen.has(p.url)) continue;
  seen.add(p.url);
  pages.push(p);
}

console.log(JSON.stringify({ navEntries: entries.length, resolved: resolved.length, pages: pages.length, tabs }, null, 2));
const byTop = {};
for (const p of pages) { const k = p.pathTitles[0]; byTop[k] = (byTop[k] || 0) + 1; }
console.log("章节统计:", JSON.stringify(byTop, null, 2));
console.log("样本:");
console.log(pages.slice(0, 8).map((p) => p.pathTitles.join(" / ") + " => " + p.url).join("\n"));

fs.mkdirSync(OUT, { recursive: true });
fs.writeFileSync(path.join(OUT, "_pages.json"), JSON.stringify(pages, null, 2), "utf8");

// ---------- 3. 抓取正文 ----------
const onlyList = process.argv.includes("--list-only");
if (onlyList) process.exit(0);

const manifest = [];
let idx = 0;
for (const p of pages) {
  idx++;
  const html = await getHtml(p.url);
  if (!html) { console.log(`[${idx}/${pages.length}] 失败 ${p.url}`); continue; }
  const $ = load(html);
  const $art = $("article.md-content__inner").first();
  let md = $art.length ? td.turndown($art.html() || "") : "";
  md = md.replace(/\n{3,}/g, "\n\n").trim();

  // 文件路径: 章节/子章节/标题.md (文件名做安全处理)
  const safe = (s) => s.replace(/[\\/:*?"<>|]/g, "_").replace(/\s+/g, " ").trim().slice(0, 80);
  const dirParts = p.pathTitles.slice(0, -1).map(safe);
  const dir = path.join(OUT, ...dirParts);
  fs.mkdirSync(dir, { recursive: true });
  const file = path.join(dir, safe(p.pathTitles[p.pathTitles.length - 1]) + ".md");
  const header = `# ${p.title}\n\n> 来源：${p.url}\n> 目录：${p.pathTitles.join(" / ")}\n\n`;
  fs.writeFileSync(file, header + md + "\n", "utf8");
  manifest.push({ url: p.url, title: p.title, pathTitles: p.pathTitles, file: path.relative(OUT, file), chars: md.length });

  if (idx % 20 === 0) console.log(`[${idx}/${pages.length}] ${p.title} (${md.length} 字)`);
  await sleep(120);
}

fs.writeFileSync(path.join(OUT, "_manifest.json"), JSON.stringify(manifest, null, 2), "utf8");
console.log(`完成：${manifest.length} 个页面，总字数 ${manifest.reduce((s, m) => s + m.chars, 0)}`);
