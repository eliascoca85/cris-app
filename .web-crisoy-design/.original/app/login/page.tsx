"use client";

import { ArrowRight, CircleAlert, Eye, EyeOff, LoaderCircle, LockKeyhole, UserRound } from "lucide-react";
import Image from "next/image";
import { useState, type FormEvent, type KeyboardEvent, type ReactNode } from "react";
import { api } from "@/lib/cliente/api";

/*
 * Neomorfismo sobre crema de etiqueta: todo es del mismo color que el fondo y se distingue
 * solo por la luz (arriba a la izquierda) y una sombra cálida (abajo a la derecha).
 * La tarjeta y el botón salen de la superficie; los campos están hundidos en ella.
 */
const relieve = "shadow-[18px_18px_40px_-6px_rgba(140,108,48,0.30),-16px_-16px_36px_-6px_rgba(255,253,246,0.95)]";
const hundido = "shadow-[inset_5px_5px_11px_rgba(140,108,48,0.22),inset_-5px_-5px_11px_rgba(255,253,246,0.95)]";
const hundidoFoco = "focus-within:shadow-[inset_6px_6px_13px_rgba(140,108,48,0.28),inset_-5px_-5px_11px_rgba(255,253,246,0.95),0_0_0_3px_rgba(245,194,17,0.55)]";

export default function Login() {
  const [usuario, setUsuario] = useState("");
  const [password, setPassword] = useState("");
  const [ver, setVer] = useState(false);
  const [mayusculas, setMayusculas] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [cargando, setCargando] = useState(false);

  async function entrar(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setCargando(true);
    try {
      await api("/auth/login", { method: "POST", body: { usuario, password, canal: "WEB" } });
      const siguiente = new URLSearchParams(location.search).get("siguiente");
      // Solo rutas del panel, para no abrir una redirección a otro sitio
      location.replace(siguiente?.startsWith("/panel") ? siguiente : "/panel");
    } catch (err) {
      setError(err instanceof Error ? err.message : "No se pudo ingresar. Intente de nuevo.");
      setCargando(false);
    }
  }

  const teclaMayus = (e: KeyboardEvent<HTMLInputElement>) => setMayusculas(e.getModifierState("CapsLock"));

  return (
    <main className="grid min-h-svh place-items-center bg-[#f2ecdf] px-4 py-10 font-[family-name:var(--font-texto)] text-[#1d2a20] selection:bg-[#f5c211]/60 selection:text-[#0d3b23]">
      <form
        onSubmit={entrar}
        className={`animate-[emerger_900ms_cubic-bezier(0.22,1,0.36,1)_both] w-full max-w-[400px] rounded-[32px] bg-[#f2ecdf] px-7 pb-8 pt-9 sm:px-10 sm:pb-10 sm:pt-11 ${relieve} motion-reduce:animate-none`}
      >
        <header className="mb-9 flex flex-col items-center text-center">
          <span className={`mb-5 grid size-[104px] place-items-center rounded-full bg-[#f2ecdf] ${relieve}`}>
            <span className={`grid size-[84px] place-items-center rounded-full ${hundido}`}>
              <Image src="/imagen/logo.webp" alt="" width={72} height={72} priority className="size-[72px] rounded-full object-cover" />
            </span>
          </span>
          <h1 className="font-[family-name:var(--font-display)] text-[2.5rem] font-extrabold leading-none tracking-[-0.025em] text-[#0d3b23] [font-variation-settings:'wdth'_88]">
            CRISOY
          </h1>
          <p className="mt-2 text-[0.9375rem] text-[#4a5a4d]">Panel administrativo</p>
        </header>

        <div className="flex flex-col gap-5">
          <Pozo id="usuario" etiqueta="Usuario" icono={<UserRound className="size-[18px]" />}>
            <input
              id="usuario"
              name="usuario"
              autoFocus
              autoComplete="username"
              autoCapitalize="none"
              spellCheck={false}
              required
              value={usuario}
              onChange={(e) => setUsuario(e.target.value)}
              onKeyUp={teclaMayus}
              className={campo}
            />
          </Pozo>

          <Pozo
            id="password"
            etiqueta="Contraseña"
            icono={<LockKeyhole className="size-[18px]" />}
            accion={
              <button
                type="button"
                onClick={() => setVer((v) => !v)}
                aria-label={ver ? "Ocultar contraseña" : "Mostrar contraseña"}
                aria-pressed={ver}
                className="mr-1.5 grid size-9 shrink-0 place-items-center rounded-full text-[#4a5a4d] transition-colors duration-200 hover:text-[#0d3b23] focus-visible:outline-2 focus-visible:outline-offset-1 focus-visible:outline-[#d4291e]"
              >
                {ver ? <EyeOff className="size-[18px]" /> : <Eye className="size-[18px]" />}
              </button>
            }
          >
            <input
              id="password"
              name="password"
              type={ver ? "text" : "password"}
              autoComplete="current-password"
              required
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              onKeyUp={teclaMayus}
              aria-describedby={mayusculas ? "aviso-mayus" : undefined}
              className={campo}
            />
          </Pozo>
          {mayusculas && (
            <p id="aviso-mayus" className="-mt-2 px-1 text-[0.8125rem] font-medium text-[#7a5a00]">
              Bloq Mayús está activado.
            </p>
          )}

          {error && (
            <p role="alert" className={`flex items-start gap-2.5 rounded-2xl px-4 py-3 text-sm font-medium text-[#a3241a] ${hundido}`}>
              <CircleAlert className="mt-px size-[18px] shrink-0" />
              {error}
            </p>
          )}

          <button
            type="submit"
            disabled={cargando}
            className="group mt-2 flex h-[52px] items-center justify-center gap-2 rounded-full bg-[#0d3b23] text-base font-semibold text-[#fbf6e8] shadow-[10px_10px_22px_-4px_rgba(13,59,35,0.45),-8px_-8px_18px_-4px_rgba(255,253,246,0.95),inset_0_1px_0_rgba(255,255,255,0.18)] transition-[background-color,box-shadow,transform] duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] hover:bg-[#17573a] active:translate-y-px active:shadow-[inset_4px_4px_10px_rgba(0,0,0,0.35),-6px_-6px_14px_-4px_rgba(255,253,246,0.9)] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#d4291e] disabled:cursor-not-allowed disabled:bg-[#e8e0cf] disabled:text-[#857a63] disabled:shadow-[inset_4px_4px_9px_rgba(140,108,48,0.2),inset_-4px_-4px_9px_rgba(255,253,246,0.9)]"
          >
            {cargando ? (
              <>
                <LoaderCircle className="size-5 animate-spin" />
                Ingresando…
              </>
            ) : (
              <>
                Ingresar
                <ArrowRight className="size-[18px] transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] group-enabled:group-hover:translate-x-[3px]" />
              </>
            )}
          </button>
        </div>

        <p className="mt-8 text-balance text-center text-[0.8125rem] leading-relaxed text-[#6b6450]">
          Almacén, producción y ventas trabajan desde la app móvil.
        </p>
      </form>
    </main>
  );
}

const campo =
  "h-full min-w-0 flex-1 bg-transparent pr-4 text-[1rem] text-[#1d2a20] caret-[#d4291e] outline-none placeholder:text-[#8a8370] [&:-webkit-autofill]:[-webkit-text-fill-color:#1d2a20] [&:-webkit-autofill]:shadow-[inset_0_0_0_100px_#ece5d6]";

/** Campo hundido en la superficie, con su etiqueta encima e icono a la izquierda. */
function Pozo({ id, etiqueta, icono, accion, children }: { id: string; etiqueta: string; icono: ReactNode; accion?: ReactNode; children: ReactNode }) {
  return (
    <div className="flex flex-col gap-2">
      <label htmlFor={id} className="px-1 text-[0.875rem] font-semibold text-[#4a5a4d]">
        {etiqueta}
      </label>
      <div
        className={`flex h-[52px] items-center rounded-2xl bg-[#ece5d6] transition-shadow duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] ${hundido} ${hundidoFoco} [&:focus-within_.icono]:text-[#0d3b23]`}
      >
        <span className="icono grid w-12 shrink-0 place-items-center text-[#857a63] transition-colors duration-200">{icono}</span>
        {children}
        {accion}
      </div>
    </div>
  );
}
