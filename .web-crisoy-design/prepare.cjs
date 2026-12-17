const fs = require('node:fs');
const path = require('node:path');
const root = __dirname;
function edit(file, changes) {
  const target = path.join(root, file);
  let src = fs.readFileSync(path.join(root, '.original', file), 'utf8').replace(/\r\n?/g, '\n');
  for (const [beforeRaw, after] of changes) {
    const before = beforeRaw.replace(/\r\n?/g, '\n');
    if (!src.includes(before)) throw new Error(`No se encontró en ${file}: ${before}`);
    src = src.replace(before, after);
  }
  fs.writeFileSync(target, src);
}

edit('components/marco.tsx', [
  ['import { Droplet,', 'import {'],
  ['import Link from "next/link";', 'import Link from "next/link";\nimport Image from "next/image";\nimport styles from "./panel.module.css";'],
  ['<nav className="flex flex-col gap-5 px-3 py-4">', '<nav aria-label="Menú principal" className={styles.navigation}>'],
  ['<div key={s.seccion}>', '<div key={s.seccion} className={styles.navGroup}>'],
  ['className="mb-1 px-2 text-[11px] font-semibold uppercase tracking-wider text-stone-400"', 'className={styles.navGroupTitle}'],
  ['href={i.ruta}', 'href={i.ruta}\n                aria-current={activo(i.ruta) ? "page" : undefined}'],
  ['"flex items-center gap-2.5 rounded-lg px-2 py-1.5 text-sm",\n                  activo(i.ruta) ? "bg-amber-50 font-medium text-amber-800" : "text-stone-600 hover:bg-stone-100 hover:text-stone-900",'.replaceAll('\n','\r\n'), 'styles.navLink,\n                  activo(i.ruta) && styles.navLinkActive,'],
  ['className="flex min-h-screen"', 'className={styles.shell}'],
  ['"fixed inset-y-0 left-0 z-40 flex w-60 flex-col border-r border-stone-200 bg-white transition-transform lg:translate-x-0"', 'styles.sidebar'],
  ['className="flex h-14 items-center gap-2 border-b border-stone-100 px-4"', 'className={styles.brand}'],
  ['<span className="rounded-lg bg-amber-100 p-1.5 text-amber-700">\r\n            <Droplet className="size-4" />\r\n          </span>', '<Image src="/imagen/logo.webp" alt="" width={42} height={42} className={styles.brandMark} />'],
  ['className="truncate font-semibold text-stone-900"', 'className="min-w-0 truncate"'],
  ['className="ml-auto lg:hidden"', 'className={cx(styles.menuToggle, styles.closeMenu)}'],
  ['className="flex-1 overflow-y-auto"', 'className={styles.sidebarScroll}'],
  ['className="border-t border-stone-100 p-3"', 'className={styles.account}'],
  ['className="truncate text-sm font-medium text-stone-800"', 'className={styles.accountName}'],
  ['className="truncate text-xs text-stone-500"', 'className={styles.accountRole}'],
  ['className="mt-2 flex gap-1"', 'className={styles.accountActions}'],
  ['className="fixed inset-0 z-30 bg-stone-900/30 lg:hidden"', 'className={styles.backdrop}'],
  ['className="flex min-w-0 flex-1 flex-col lg:pl-60"', 'className={styles.workspace}'],
  ['className="sticky top-0 z-20 flex h-14 items-center gap-3 border-b border-stone-200 bg-white/90 px-4 backdrop-blur lg:hidden"', 'className={styles.mobileHeader}'],
  ['<button onClick={() => setMenuMovil(true)}', '<button className={styles.menuToggle} onClick={() => setMenuMovil(true)}'],
  ['className="border-b border-sky-100 bg-sky-50 px-6 py-1.5 text-xs text-sky-800"', 'className={styles.readOnly}'],
  ['className="mx-auto w-full max-w-7xl flex-1 p-4 sm:p-6"', 'className={styles.content}'],
]);

edit('components/ui.tsx', [
  ['// Componentes base', 'import styles from "./panel.module.css";\n\n// Componentes base'],
  ['"bg-amber-600 text-white hover:bg-amber-700 disabled:bg-amber-300"', 'styles.primary'],
  ['"border border-stone-300 bg-white text-stone-700 hover:bg-stone-50 disabled:text-stone-400"', 'styles.secondary'],
  ['"bg-red-600 text-white hover:bg-red-700 disabled:bg-red-300"', 'styles.danger'],
  ['"bg-emerald-600 text-white hover:bg-emerald-700 disabled:bg-emerald-300"', 'styles.success'],
  ['"text-stone-600 hover:bg-stone-100 disabled:text-stone-300"', 'styles.ghost'],
  ['"inline-flex items-center justify-center gap-1.5 rounded-lg font-medium transition-colors disabled:cursor-not-allowed"', 'styles.button'],
  ['chico ? "px-2.5 py-1 text-xs" : "px-3.5 py-2 text-sm"', 'chico && styles.buttonSmall'],
  ['"w-full rounded-lg border border-stone-300 bg-white px-3 py-2 text-sm text-stone-900 placeholder:text-stone-400 focus:border-amber-500 focus:outline-none focus:ring-2 focus:ring-amber-500/20 disabled:bg-stone-100"', 'styles.input'],
  ['"flex min-w-0 flex-col gap-1", className', 'styles.field, className'],
  ['className="text-xs font-medium text-stone-600"', 'className={styles.fieldLabel}'],
  ['accent-amber-600', 'accent-[#0d3b23]'],
  ['"rounded-xl border border-stone-200 bg-white shadow-sm", className', 'styles.card, className'],
  ['className="flex flex-wrap items-center justify-between gap-2 border-b border-stone-100 px-4 py-3"', 'className={styles.cardHeader}'],
  ['className="text-sm font-semibold text-stone-800"', 'className={styles.cardTitle}'],
  ['sinPadding ? "" : "p-4"', 'sinPadding ? "" : styles.cardBody'],
  ['className="mb-5 flex flex-wrap items-end justify-between gap-3"', 'className={styles.pageHeader}'],
  ['className="text-xl font-semibold text-stone-900"', 'className={styles.pageTitle}'],
  ['className="mt-0.5 text-sm text-stone-500"', 'className={styles.pageDescription}'],
  ['{acciones && <div className="flex flex-wrap gap-2">{acciones}</div>}\r\n    </div>', '{acciones && <div className={styles.headerActions}>{acciones}</div>}\n    </div>'],
  ['className="mb-4 grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-5"', 'className={styles.filters}'],
  ['className="rounded-xl border border-stone-200 bg-white p-4 shadow-sm"', 'className={cx(styles.kpi, { stone: "", verde: styles.kpiGreen, ambar: styles.kpiGold, rojo: styles.kpiRed, azul: styles.kpiSoft, violeta: "" }[tono])}'],
  ['className="flex items-center justify-between">\r\n        <span className="text-xs font-medium uppercase tracking-wide text-stone-500"', 'className={styles.kpiTop}>\n        <span className={styles.kpiLabel}'],
  ['className={cx("rounded-lg p-1.5", TONOS[tono])}', 'className={styles.kpiIcon}'],
  ['className="mt-2 text-2xl font-semibold text-stone-900"', 'className={styles.kpiValue}'],
  ['{detalle && <div className="mt-1 text-xs text-stone-500">', '{detalle && <div className={styles.kpiDetail}>'],
  ['<div className="overflow-x-auto">', '<div className={styles.tableScroll}>'],
  ['<table className="w-full text-sm">', '<table className={styles.table}>'],
  ['className="border-b border-stone-200 text-left text-xs uppercase tracking-wide text-stone-500"', 'className="text-left"'],
  ['className="flex items-center justify-between border-t border-stone-100 px-3 py-2 text-xs text-stone-500"', 'className={styles.pagination}'],
  ['className="mb-4 flex gap-1 overflow-x-auto border-b border-stone-200"', 'className={styles.tabs}'],
  ['"-mb-px whitespace-nowrap border-b-2 px-3 py-2 text-sm font-medium"', 'styles.tab'],
  ['o.valor === valor ? "border-amber-600 text-amber-700" : "border-transparent text-stone-500 hover:text-stone-800"', 'o.valor === valor && styles.tabActive'],
  ['className="fixed inset-0 z-50 flex items-start justify-center overflow-y-auto bg-stone-900/40 p-4 sm:items-center"', 'className={styles.modalBackdrop}'],
  ['"my-8 w-full rounded-xl bg-white shadow-xl", w', 'styles.modal, w'],
  ['className="flex items-center justify-between border-b border-stone-100 px-5 py-3"', 'className={styles.modalHeader}'],
  ['className="rounded p-1 text-stone-400 hover:bg-stone-100"', 'className={styles.modalClose}'],
  ['className="fixed bottom-4 right-4 z-[60] flex w-80 flex-col gap-2"', 'className={styles.toastStack}'],
  ['cx("rounded-lg px-4 py-3 text-sm text-white shadow-lg", n.tono === "exito" ? "bg-emerald-600" : "bg-red-600")', 'cx(styles.toast, n.tono === "exito" ? styles.toastSuccess : styles.toastError)'],
]);

edit('app/panel/page.tsx', [
  ['import Link from "next/link";', 'import Link from "next/link";\nimport styles from "@/components/panel.module.css";'],
  ['className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4"', 'className={styles.dashboardGrid}'],
  ['className="mt-4 grid grid-cols-1 gap-4 lg:grid-cols-3"', 'className={styles.dashboardRow}'],
  ['className="lg:col-span-2"', ''],
  ['className="mt-4 grid grid-cols-1 gap-4 lg:grid-cols-3"', 'className={styles.dashboardRow}'],
  ['className="lg:col-span-2"', ''],
  ['stroke="#e7e5e4"', 'stroke="#d2dccf"'],
  ['fill="#d97706" radius={[4, 4, 0, 0]}', 'fill="#17573a" radius={[6, 6, 0, 0]}'],
  ['<Tarjeta titulo="Pendientes">', '<Tarjeta titulo="Pendientes" className={styles.pending}>'],
  ['<ul className="flex flex-col gap-2 text-sm">', '<ul className={styles.pendingList}>'],
]);

edit('app/login/page.tsx', [
  ['import Image from "next/image";', 'import Image from "next/image";\nimport styles from "@/components/panel.module.css";'],
  ['const relieve = "shadow-[18px_18px_40px_-6px_rgba(140,108,48,0.30),-16px_-16px_36px_-6px_rgba(255,253,246,0.95)]";\r\nconst hundido = "shadow-[inset_5px_5px_11px_rgba(140,108,48,0.22),inset_-5px_-5px_11px_rgba(255,253,246,0.95)]";\r\nconst hundidoFoco = "focus-within:shadow-[inset_6px_6px_13px_rgba(140,108,48,0.28),inset_-5px_-5px_11px_rgba(255,253,246,0.95),0_0_0_3px_rgba(245,194,17,0.55)]";', ''],
  ['className="grid min-h-svh place-items-center bg-[#f2ecdf] px-4 py-10 font-[family-name:var(--font-texto)] text-[#1d2a20] selection:bg-[#f5c211]/60 selection:text-[#0d3b23]"', 'className={styles.login}'],
  ['className={`animate-[emerger_900ms_cubic-bezier(0.22,1,0.36,1)_both] w-full max-w-[400px] rounded-[32px] bg-[#f2ecdf] px-7 pb-8 pt-9 sm:px-10 sm:pb-10 sm:pt-11 ${relieve} motion-reduce:animate-none`}', 'className={styles.loginCard}'],
  ['className={`mb-5 grid size-[104px] place-items-center rounded-full bg-[#f2ecdf] ${relieve}`}', 'className={styles.loginMedallion}'],
  ['className={`grid size-[84px] place-items-center rounded-full ${hundido}`}', 'className="grid size-[84px] place-items-center rounded-full"'],
  ['className="font-[family-name:var(--font-display)] text-[2.5rem] font-extrabold leading-none tracking-[-0.025em] text-[#0d3b23] [font-variation-settings:\'wdth\'_88]"', 'className={styles.loginTitle}'],
  ['className="mr-1.5 grid size-9 shrink-0 place-items-center rounded-full text-[#4a5a4d] transition-colors duration-200 hover:text-[#0d3b23] focus-visible:outline-2 focus-visible:outline-offset-1 focus-visible:outline-[#d4291e]"', 'className={styles.loginEye}'],
  ['className={`flex items-start gap-2.5 rounded-2xl px-4 py-3 text-sm font-medium text-[#a3241a] ${hundido}`}', 'className={styles.loginError}'],
  ['className="group mt-2 flex h-[52px] items-center justify-center gap-2 rounded-full bg-[#0d3b23] text-base font-semibold text-[#fbf6e8] shadow-[10px_10px_22px_-4px_rgba(13,59,35,0.45),-8px_-8px_18px_-4px_rgba(255,253,246,0.95),inset_0_1px_0_rgba(255,255,255,0.18)] transition-[background-color,box-shadow,transform] duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] hover:bg-[#17573a] active:translate-y-px active:shadow-[inset_4px_4px_10px_rgba(0,0,0,0.35),-6px_-6px_14px_-4px_rgba(255,253,246,0.9)] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#d4291e] disabled:cursor-not-allowed disabled:bg-[#e8e0cf] disabled:text-[#857a63] disabled:shadow-[inset_4px_4px_9px_rgba(140,108,48,0.2),inset_-4px_-4px_9px_rgba(255,253,246,0.9)]"', 'className={styles.loginSubmit}'],
  ['const campo =\r\n  "h-full min-w-0 flex-1 bg-transparent pr-4 text-[1rem] text-[#1d2a20] caret-[#d4291e] outline-none placeholder:text-[#8a8370] [&:-webkit-autofill]:[-webkit-text-fill-color:#1d2a20] [&:-webkit-autofill]:shadow-[inset_0_0_0_100px_#ece5d6]";', 'const campo = styles.loginInput;'],
  ['className={`flex h-[52px] items-center rounded-2xl bg-[#ece5d6] transition-shadow duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] ${hundido} ${hundidoFoco} [&:focus-within_.icono]:text-[#0d3b23]`}', 'className={styles.loginWell}'],
]);
console.log('Preparados 4 archivos de presentación; consultas y callbacks conservados.');
