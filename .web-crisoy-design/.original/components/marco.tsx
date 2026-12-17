"use client";

import { Droplet, KeyRound, LogOut, Menu as IconoMenu, X } from "lucide-react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState, type FormEvent, type ReactNode } from "react";
import { api } from "@/lib/cliente/api";
import { useConfig, useSesion } from "@/lib/cliente/hooks";
import { MENU } from "./menu";
import { Boton, Campo, Cargando, cx, Entrada, MensajeError, Modal, useAvisos } from "./ui";

async function cerrarSesion() {
  await api("/auth/logout", { method: "POST" }).catch(() => undefined);
  location.replace("/login");
}

export function Marco({ children }: { children: ReactNode }) {
  const { data: sesion, isLoading } = useSesion();
  const config = useConfig();
  const ruta = usePathname();
  const [menuMovil, setMenuMovil] = useState(false);
  const [cambiarClave, setCambiarClave] = useState(false);

  if (isLoading || !sesion) return <Cargando />;

  const puede = (p: string[]) => !p.length || p.some((x) => sesion.permisos.includes(x));
  const activo = (r: string) => (r === "/panel" ? ruta === "/panel" : ruta === r || ruta.startsWith(`${r}/`));
  const soloLectura = !sesion.roles.includes("ADMINISTRADOR");

  const navegacion = (
    <nav className="flex flex-col gap-5 px-3 py-4">
      {MENU.map((s) => {
        const items = s.items.filter((i) => puede(i.permisos));
        if (!items.length) return null;
        return (
          <div key={s.seccion}>
            <p className="mb-1 px-2 text-[11px] font-semibold uppercase tracking-wider text-stone-400">{s.seccion}</p>
            {items.map((i) => (
              <Link
                key={i.ruta}
                href={i.ruta}
                onClick={() => setMenuMovil(false)}
                className={cx(
                  "flex items-center gap-2.5 rounded-lg px-2 py-1.5 text-sm",
                  activo(i.ruta) ? "bg-amber-50 font-medium text-amber-800" : "text-stone-600 hover:bg-stone-100 hover:text-stone-900",
                )}
              >
                <i.icono className="size-4 shrink-0" />
                {i.etiqueta}
              </Link>
            ))}
          </div>
        );
      })}
    </nav>
  );

  return (
    <div className="flex min-h-screen">
      {/* Lateral */}
      <aside
        className={cx(
          "fixed inset-y-0 left-0 z-40 flex w-60 flex-col border-r border-stone-200 bg-white transition-transform lg:translate-x-0",
          menuMovil ? "translate-x-0" : "-translate-x-full",
        )}
      >
        <div className="flex h-14 items-center gap-2 border-b border-stone-100 px-4">
          <span className="rounded-lg bg-amber-100 p-1.5 text-amber-700">
            <Droplet className="size-4" />
          </span>
          <span className="truncate font-semibold text-stone-900">{config?.empresaNombre ?? "CRISOY"}</span>
          <button className="ml-auto lg:hidden" onClick={() => setMenuMovil(false)} aria-label="Cerrar menú">
            <X className="size-4" />
          </button>
        </div>
        <div className="flex-1 overflow-y-auto">{navegacion}</div>
        <div className="border-t border-stone-100 p-3">
          <p className="truncate text-sm font-medium text-stone-800">{sesion.nombre}</p>
          <p className="truncate text-xs text-stone-500">
            {sesion.usuario} · {sesion.roles.map((r) => r.toLowerCase()).join(", ")}
          </p>
          <div className="mt-2 flex gap-1">
            <Boton variante="fantasma" chico icono={<KeyRound className="size-3.5" />} onClick={() => setCambiarClave(true)}>
              Contraseña
            </Boton>
            <Boton variante="fantasma" chico icono={<LogOut className="size-3.5" />} onClick={cerrarSesion}>
              Salir
            </Boton>
          </div>
        </div>
      </aside>
      {menuMovil && <div className="fixed inset-0 z-30 bg-stone-900/30 lg:hidden" onClick={() => setMenuMovil(false)} />}

      <div className="flex min-w-0 flex-1 flex-col lg:pl-60">
        <header className="sticky top-0 z-20 flex h-14 items-center gap-3 border-b border-stone-200 bg-white/90 px-4 backdrop-blur lg:hidden">
          <button onClick={() => setMenuMovil(true)} aria-label="Abrir menú">
            <IconoMenu className="size-5" />
          </button>
          <span className="font-semibold">{config?.empresaNombre ?? "CRISOY"}</span>
        </header>
        {soloLectura && (
          <div className="border-b border-sky-100 bg-sky-50 px-6 py-1.5 text-xs text-sky-800">Acceso de consulta: puede ver toda la información, pero no registrar ni modificar.</div>
        )}
        <main className="mx-auto w-full max-w-7xl flex-1 p-4 sm:p-6">{children}</main>
      </div>

      <CambioPassword abierto={cambiarClave || sesion.debeCambiarPassword} obligatorio={sesion.debeCambiarPassword} cerrar={() => setCambiarClave(false)} />
    </div>
  );
}

function CambioPassword({ abierto, obligatorio, cerrar }: { abierto: boolean; obligatorio: boolean; cerrar: () => void }) {
  const [actual, setActual] = useState("");
  const [nueva, setNueva] = useState("");
  const [repetir, setRepetir] = useState("");
  const [error, setError] = useState<unknown>(null);
  const [cargando, setCargando] = useState(false);
  const avisos = useAvisos();

  async function guardar(e: FormEvent) {
    e.preventDefault();
    setError(null);
    if (nueva !== repetir) return setError(new Error("Las contraseñas no coinciden"));
    setCargando(true);
    try {
      await api("/auth/cambiar-password", { method: "POST", body: { actual, nueva } });
      avisos.exito("Contraseña actualizada");
      // Recarga para tomar el perfil sin la marca de cambio obligatorio
      if (obligatorio) location.reload();
      else {
        setActual("");
        setNueva("");
        setRepetir("");
        cerrar();
      }
    } catch (err) {
      setError(err);
    } finally {
      setCargando(false);
    }
  }

  return (
    <Modal abierto={abierto} cerrar={obligatorio ? () => undefined : cerrar} titulo={obligatorio ? "Cambie su contraseña para continuar" : "Cambiar contraseña"} ancho="sm">
      <form onSubmit={guardar} className="flex flex-col gap-3">
        {obligatorio && <p className="text-sm text-stone-600">Está usando una contraseña temporal. Elija una nueva para seguir usando el sistema.</p>}
        <Campo etiqueta="Contraseña actual">
          <Entrada type="password" autoComplete="current-password" value={actual} onChange={(e) => setActual(e.target.value)} required />
        </Campo>
        <Campo etiqueta="Nueva contraseña" ayuda="Mínimo 8 caracteres, con letras y números">
          <Entrada type="password" autoComplete="new-password" value={nueva} onChange={(e) => setNueva(e.target.value)} required />
        </Campo>
        <Campo etiqueta="Repetir nueva contraseña">
          <Entrada type="password" autoComplete="new-password" value={repetir} onChange={(e) => setRepetir(e.target.value)} required />
        </Campo>
        <MensajeError error={error} />
        <div className="flex justify-end gap-2">
          {obligatorio ? (
            <Boton variante="secundario" onClick={cerrarSesion}>
              Salir
            </Boton>
          ) : (
            <Boton variante="secundario" onClick={cerrar}>
              Cancelar
            </Boton>
          )}
          <Boton type="submit" cargando={cargando}>
            Guardar
          </Boton>
        </div>
      </form>
    </Modal>
  );
}
