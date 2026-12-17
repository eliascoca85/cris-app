"use client";

import styles from "./panel.module.css";

// Componentes base del panel administrativo (Tailwind, sin librerías de UI).
import { ChevronLeft, ChevronRight, Loader2, X } from "lucide-react";
import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
  type ButtonHTMLAttributes,
  type InputHTMLAttributes,
  type ReactNode,
  type SelectHTMLAttributes,
  type TextareaHTMLAttributes,
} from "react";

export const cx = (...c: (string | false | null | undefined)[]) => c.filter(Boolean).join(" ");

// ─── Botones ───

type Variante = "primario" | "secundario" | "peligro" | "fantasma" | "exito";
const VARIANTES: Record<Variante, string> = {
  primario: styles.primary,
  secundario: styles.secondary,
  peligro: styles.danger,
  exito: styles.success,
  fantasma: styles.ghost,
};

export function Boton({
  variante = "primario",
  chico,
  cargando,
  icono,
  className,
  children,
  disabled,
  type = "button",
  ...p
}: ButtonHTMLAttributes<HTMLButtonElement> & { variante?: Variante; chico?: boolean; cargando?: boolean; icono?: ReactNode }) {
  return (
    <button
      type={type}
      disabled={disabled || cargando}
      className={cx(
        styles.button,
        chico && styles.buttonSmall,
        VARIANTES[variante],
        className,
      )}
      {...p}
    >
      {cargando ? <Loader2 className="size-4 animate-spin" /> : icono}
      {children}
    </button>
  );
}

// ─── Formularios ───

const claseEntrada =
  styles.input;

export function Campo({ etiqueta, error, ayuda, children, className }: { etiqueta?: ReactNode; error?: string; ayuda?: ReactNode; children: ReactNode; className?: string }) {
  return (
    <label className={cx(styles.field, className)}>
      {etiqueta && <span className={styles.fieldLabel}>{etiqueta}</span>}
      {children}
      {ayuda && !error && <span className="text-xs text-stone-500">{ayuda}</span>}
      {error && <span className="text-xs text-red-600">{error}</span>}
    </label>
  );
}

export function Entrada({ className, ...p }: InputHTMLAttributes<HTMLInputElement>) {
  return <input className={cx(claseEntrada, className)} {...p} />;
}

export function Selector({ className, children, ...p }: SelectHTMLAttributes<HTMLSelectElement>) {
  return (
    <select className={cx(claseEntrada, "pr-8", className)} {...p}>
      {children}
    </select>
  );
}

export function AreaTexto({ className, ...p }: TextareaHTMLAttributes<HTMLTextAreaElement>) {
  return <textarea className={cx(claseEntrada, "min-h-20", className)} {...p} />;
}

export function Casilla({ etiqueta, ...p }: InputHTMLAttributes<HTMLInputElement> & { etiqueta: ReactNode }) {
  return (
    <label className="inline-flex cursor-pointer items-center gap-2 text-sm text-stone-700">
      <input type="checkbox" className="size-4 rounded border-stone-300 accent-[#0d3b23]" {...p} />
      {etiqueta}
    </label>
  );
}

// ─── Contenedores ───

export function Tarjeta({ titulo, acciones, children, className, sinPadding }: { titulo?: ReactNode; acciones?: ReactNode; children: ReactNode; className?: string; sinPadding?: boolean }) {
  return (
    <section className={cx(styles.card, className)}>
      {(titulo || acciones) && (
        <header className={styles.cardHeader}>
          <h2 className={styles.cardTitle}>{titulo}</h2>
          {acciones && <div className="flex flex-wrap gap-2">{acciones}</div>}
        </header>
      )}
      <div className={sinPadding ? "" : styles.cardBody}>{children}</div>
    </section>
  );
}

export function Encabezado({ titulo, descripcion, acciones }: { titulo: ReactNode; descripcion?: ReactNode; acciones?: ReactNode }) {
  return (
    <div className={styles.pageHeader}>
      <div>
        <h1 className={styles.pageTitle}>{titulo}</h1>
        {descripcion && <p className={styles.pageDescription}>{descripcion}</p>}
      </div>
      {acciones && <div className={styles.headerActions}>{acciones}</div>}
    </div>
  );
}

export function Filtros({ children }: { children: ReactNode }) {
  return <div className={styles.filters}>{children}</div>;
}

export function Kpi({ titulo, valor, detalle, icono, tono = "stone" }: { titulo: string; valor: ReactNode; detalle?: ReactNode; icono?: ReactNode; tono?: Tono }) {
  return (
    <div className={cx(styles.kpi, { stone: "", verde: styles.kpiGreen, ambar: styles.kpiGold, rojo: styles.kpiRed, azul: styles.kpiSoft, violeta: "" }[tono])}>
      <div className={styles.kpiTop}>
        <span className={styles.kpiLabel}>{titulo}</span>
        {icono && <span className={styles.kpiIcon}>{icono}</span>}
      </div>
      <div className={styles.kpiValue}>{valor}</div>
      {detalle && <div className={styles.kpiDetail}>{detalle}</div>}
    </div>
  );
}

export function Dato({ etiqueta, children }: { etiqueta: string; children: ReactNode }) {
  return (
    <div className="min-w-0">
      <dt className="text-xs text-stone-500">{etiqueta}</dt>
      <dd className="mt-0.5 break-words text-sm text-stone-900">{children ?? "—"}</dd>
    </div>
  );
}

export function Datos({ children, columnas = 3 }: { children: ReactNode; columnas?: 2 | 3 | 4 }) {
  const c = { 2: "sm:grid-cols-2", 3: "sm:grid-cols-3", 4: "sm:grid-cols-4" }[columnas];
  return <dl className={cx("grid grid-cols-1 gap-4", c)}>{children}</dl>;
}

// ─── Insignias ───

export type Tono = "stone" | "verde" | "rojo" | "ambar" | "azul" | "violeta";
const TONOS: Record<Tono, string> = {
  stone: "bg-stone-100 text-stone-700",
  verde: "bg-emerald-50 text-emerald-700",
  rojo: "bg-red-50 text-red-700",
  ambar: "bg-amber-50 text-amber-800",
  azul: "bg-sky-50 text-sky-700",
  violeta: "bg-violet-50 text-violet-700",
};

export function Insignia({ tono = "stone", children }: { tono?: Tono; children: ReactNode }) {
  return <span className={cx("inline-flex items-center whitespace-nowrap rounded-full px-2 py-0.5 text-xs font-medium", TONOS[tono])}>{children}</span>;
}

/** Colores consistentes para los estados del sistema. */
const TONO_ESTADO: Record<string, Tono> = {
  ACTIVO: "verde",
  CONFIRMADA: "verde",
  COBRADA: "verde",
  VALIDO: "verde",
  RETIRADA: "violeta",
  VERIFICADO: "verde",
  APROBADO: "verde",
  CERRADA: "azul",
  ABIERTA: "ambar",
  PENDIENTE: "ambar",
  PARCIAL: "ambar",
  PENDIENTE_VERIFICACION: "ambar",
  EN_USO: "azul",
  DISPONIBLE: "verde",
  AGOTADO: "stone",
  VACIO: "stone",
  ANULADA: "rojo",
  ANULADO: "rojo",
  RECHAZADO: "rojo",
  VENCIDO: "rojo",
  INACTIVO: "stone",
};

export function Estado({ valor }: { valor: string | null | undefined }) {
  if (!valor) return <>—</>;
  return <Insignia tono={TONO_ESTADO[valor] ?? "stone"}>{valor.replaceAll("_", " ").toLowerCase().replace(/^./, (c) => c.toUpperCase())}</Insignia>;
}

// ─── Tabla ───

export interface Columna<T> {
  titulo: ReactNode;
  celda: (fila: T, i: number) => ReactNode;
  clase?: string;
  derecha?: boolean;
}

export function Tabla<T>({
  columnas,
  filas,
  cargando,
  vacio = "Sin registros",
  clave,
  alClic,
  pie,
}: {
  columnas: Columna<T>[];
  filas: T[] | undefined;
  cargando?: boolean;
  vacio?: ReactNode;
  clave?: (f: T, i: number) => string | number;
  alClic?: (f: T) => void;
  pie?: ReactNode;
}) {
  return (
    <div className={styles.tableScroll}>
      <table className={styles.table}>
        <thead>
          <tr className="text-left">
            {columnas.map((c, i) => (
              <th key={i} className={cx("whitespace-nowrap px-3 py-2.5 font-medium", c.derecha && "text-right", c.clase)}>
                {c.titulo}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {cargando && !filas?.length ? (
            <tr>
              <td colSpan={columnas.length} className="px-3 py-10 text-center text-stone-400">
                <Loader2 className="mx-auto size-5 animate-spin" />
              </td>
            </tr>
          ) : !filas?.length ? (
            <tr>
              <td colSpan={columnas.length} className="px-3 py-10 text-center text-stone-400">
                {vacio}
              </td>
            </tr>
          ) : (
            filas.map((f, i) => (
              <tr
                key={clave ? clave(f, i) : ((f as { id?: string }).id ?? i)}
                onClick={alClic ? () => alClic(f) : undefined}
                className={cx("border-b border-stone-100 last:border-0", alClic && "cursor-pointer hover:bg-amber-50/50")}
              >
                {columnas.map((c, j) => (
                  <td key={j} className={cx("px-3 py-2.5 align-top text-stone-700", c.derecha && "text-right tabular-nums", c.clase)}>
                    {c.celda(f, i)}
                  </td>
                ))}
              </tr>
            ))
          )}
        </tbody>
        {pie && <tfoot className="border-t border-stone-200 font-medium">{pie}</tfoot>}
      </table>
    </div>
  );
}

export function Paginacion({ pagina, paginas, total, cambiar }: { pagina: number; paginas: number; total: number; cambiar: (p: number) => void }) {
  if (!total) return null;
  return (
    <div className={styles.pagination}>
      <span>{total.toLocaleString("es-BO")} registros</span>
      <div className="flex items-center gap-1">
        <Boton variante="fantasma" chico disabled={pagina <= 1} onClick={() => cambiar(pagina - 1)} aria-label="Anterior">
          <ChevronLeft className="size-4" />
        </Boton>
        <span>
          Página {pagina} de {Math.max(paginas, 1)}
        </span>
        <Boton variante="fantasma" chico disabled={pagina >= paginas} onClick={() => cambiar(pagina + 1)} aria-label="Siguiente">
          <ChevronRight className="size-4" />
        </Boton>
      </div>
    </div>
  );
}

// ─── Pestañas ───

export function Pestanas<T extends string>({ opciones, valor, cambiar }: { opciones: { valor: T; etiqueta: ReactNode }[]; valor: T; cambiar: (v: T) => void }) {
  return (
    <div className={styles.tabs}>
      {opciones.map((o) => (
        <button
          key={o.valor}
          type="button"
          onClick={() => cambiar(o.valor)}
          className={cx(
            styles.tab,
            o.valor === valor && styles.tabActive,
          )}
        >
          {o.etiqueta}
        </button>
      ))}
    </div>
  );
}

// ─── Modal ───

export function Modal({
  abierto,
  cerrar,
  titulo,
  children,
  pie,
  ancho = "md",
}: {
  abierto: boolean;
  cerrar: () => void;
  titulo: ReactNode;
  children: ReactNode;
  pie?: ReactNode;
  ancho?: "sm" | "md" | "lg" | "xl";
}) {
  useEffect(() => {
    if (!abierto) return;
    const esc = (e: KeyboardEvent) => e.key === "Escape" && cerrar();
    window.addEventListener("keydown", esc);
    return () => window.removeEventListener("keydown", esc);
  }, [abierto, cerrar]);

  if (!abierto) return null;
  const w = { sm: "max-w-sm", md: "max-w-lg", lg: "max-w-2xl", xl: "max-w-4xl" }[ancho];
  return (
    <div className={styles.modalBackdrop} onMouseDown={cerrar}>
      <div role="dialog" aria-modal className={cx(styles.modal, w)} onMouseDown={(e) => e.stopPropagation()}>
        <header className={styles.modalHeader}>
          <h3 className="font-semibold text-stone-900">{titulo}</h3>
          <button type="button" onClick={cerrar} className={styles.modalClose} aria-label="Cerrar">
            <X className="size-4" />
          </button>
        </header>
        <div className="px-5 py-4">{children}</div>
        {pie && <footer className="flex justify-end gap-2 border-t border-stone-100 px-5 py-3">{pie}</footer>}
      </div>
    </div>
  );
}

// ─── Estados de carga ───

export function Cargando() {
  return (
    <div className="flex justify-center py-16 text-stone-400">
      <Loader2 className="size-6 animate-spin" />
    </div>
  );
}

export function Aviso({ tono = "ambar", children }: { tono?: Tono; children: ReactNode }) {
  return <div className={cx("rounded-lg px-3 py-2 text-sm", TONOS[tono])}>{children}</div>;
}

export function MensajeError({ error }: { error: unknown }) {
  if (!error) return null;
  return <Aviso tono="rojo">{error instanceof Error ? error.message : "Ocurrió un error"}</Aviso>;
}

// ─── Notificaciones ───

type Notificacion = { id: number; tono: "exito" | "error"; texto: string };
const CtxAviso = createContext<{ exito: (t: string) => void; error: (t: unknown) => void } | null>(null);

export function ProveedorAvisos({ children }: { children: ReactNode }) {
  const [lista, setLista] = useState<Notificacion[]>([]);
  const agregar = useCallback((tono: Notificacion["tono"], texto: string) => {
    const id = Date.now() + Math.random();
    setLista((l) => [...l, { id, tono, texto }]);
    setTimeout(() => setLista((l) => l.filter((n) => n.id !== id)), tono === "error" ? 6000 : 3500);
  }, []);
  const [valor] = useState(() => ({
    exito: (t: string) => agregar("exito", t),
    error: (e: unknown) => agregar("error", e instanceof Error ? e.message : String(e)),
  }));
  return (
    <CtxAviso.Provider value={valor}>
      {children}
      <div className={styles.toastStack}>
        {lista.map((n) => (
          <div
            key={n.id}
            className={cx(styles.toast, n.tono === "exito" ? styles.toastSuccess : styles.toastError)}
          >
            {n.texto}
          </div>
        ))}
      </div>
    </CtxAviso.Provider>
  );
}

export function useAvisos() {
  const c = useContext(CtxAviso);
  if (!c) throw new Error("useAvisos fuera de ProveedorAvisos");
  return c;
}

// ─── Utilidades de formulario ───

/** Estado de formulario simple: valores + setter por campo. */
export function useFormulario<T extends Record<string, unknown>>(inicial: T) {
  const [valores, setValores] = useState<T>(inicial);
  const campo = <K extends keyof T>(k: K) => ({
    value: (valores[k] ?? "") as string,
    onChange: (e: { target: { value: string } }) => setValores((v) => ({ ...v, [k]: e.target.value })),
  });
  return { valores, setValores, campo, poner: <K extends keyof T>(k: K, v: T[K]) => setValores((x) => ({ ...x, [k]: v })) };
}
