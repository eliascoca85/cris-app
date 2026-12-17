"use client";

import { ArrowRight, CircleAlert, Eye, EyeOff, LoaderCircle, LockKeyhole, UserRound } from "lucide-react";
import Image from "next/image";
import styles from "@/components/panel.module.css";
import { useState, type FormEvent, type KeyboardEvent, type ReactNode } from "react";
import { api } from "@/lib/cliente/api";

/*
 * Neomorfismo sobre crema de etiqueta: todo es del mismo color que el fondo y se distingue
 * solo por la luz (arriba a la izquierda) y una sombra cálida (abajo a la derecha).
 * La tarjeta y el botón salen de la superficie; los campos están hundidos en ella.
 */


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
    <main className={styles.login}>
      <form
        onSubmit={entrar}
        className={styles.loginCard}
      >
        <header className="mb-9 flex flex-col items-center text-center">
          <span className={styles.loginMedallion}>
            <span className="grid size-[84px] place-items-center rounded-full">
              <Image src="/imagen/logo.webp" alt="" width={72} height={72} priority className="size-[72px] rounded-full object-cover" />
            </span>
          </span>
          <h1 className={styles.loginTitle}>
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
                className={styles.loginEye}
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
            <p role="alert" className={styles.loginError}>
              <CircleAlert className="mt-px size-[18px] shrink-0" />
              {error}
            </p>
          )}

          <button
            type="submit"
            disabled={cargando}
            className={styles.loginSubmit}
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

const campo = styles.loginInput;

/** Campo hundido en la superficie, con su etiqueta encima e icono a la izquierda. */
function Pozo({ id, etiqueta, icono, accion, children }: { id: string; etiqueta: string; icono: ReactNode; accion?: ReactNode; children: ReactNode }) {
  return (
    <div className="flex flex-col gap-2">
      <label htmlFor={id} className="px-1 text-[0.875rem] font-semibold text-[#4a5a4d]">
        {etiqueta}
      </label>
      <div
        className={styles.loginWell}
      >
        <span className="icono grid w-12 shrink-0 place-items-center text-[#857a63] transition-colors duration-200">{icono}</span>
        {children}
        {accion}
      </div>
    </div>
  );
}
