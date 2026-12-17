"use client";

import { KeyRound, LogOut, Menu as IconoMenu, X } from "lucide-react";
import Link from "next/link";
import Image from "next/image";
import styles from "./panel.module.css";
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
    <nav aria-label="Menú principal" className={styles.navigation}>
      {MENU.map((s) => {
        const items = s.items.filter((i) => puede(i.permisos));
        if (!items.length) return null;
        return (
          <div key={s.seccion} className={styles.navGroup}>
            <p className={styles.navGroupTitle}>{s.seccion}</p>
            {items.map((i) => (
              <Link
                key={i.ruta}
                href={i.ruta}
                aria-current={activo(i.ruta) ? "page" : undefined}
                onClick={() => setMenuMovil(false)}
                className={cx(
                  styles.navLink,
                  activo(i.ruta) && styles.navLinkActive,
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
    <div className={styles.shell}>
      {/* Lateral */}
      <aside
        className={cx(
          styles.sidebar,
          menuMovil ? "translate-x-0" : "-translate-x-full",
        )}
      >
        <div className={styles.brand}>
          <Image src="/imagen/logo.webp" alt="" width={42} height={42} className={styles.brandMark} />
          <span className="min-w-0 truncate">{config?.empresaNombre ?? "CRISOY"}</span>
          <button className={cx(styles.menuToggle, styles.closeMenu)} onClick={() => setMenuMovil(false)} aria-label="Cerrar menú">
            <X className="size-4" />
          </button>
        </div>
        <div className={styles.sidebarScroll}>{navegacion}</div>
        <div className={styles.account}>
          <p className={styles.accountName}>{sesion.nombre}</p>
          <p className={styles.accountRole}>
            {sesion.usuario} · {sesion.roles.map((r) => r.toLowerCase()).join(", ")}
          </p>
          <div className={styles.accountActions}>
            <Boton variante="fantasma" chico icono={<KeyRound className="size-3.5" />} onClick={() => setCambiarClave(true)}>
              Contraseña
            </Boton>
            <Boton variante="fantasma" chico icono={<LogOut className="size-3.5" />} onClick={cerrarSesion}>
              Salir
            </Boton>
          </div>
        </div>
      </aside>
      {menuMovil && <div className={styles.backdrop} onClick={() => setMenuMovil(false)} />}

      <div className={styles.workspace}>
        <header className={styles.mobileHeader}>
          <button className={styles.menuToggle} onClick={() => setMenuMovil(true)} aria-label="Abrir menú">
            <IconoMenu className="size-5" />
          </button>
          <span className="font-semibold">{config?.empresaNombre ?? "CRISOY"}</span>
        </header>
        {soloLectura && (
          <div className={styles.readOnly}>Acceso de consulta: puede ver toda la información, pero no registrar ni modificar.</div>
        )}
        <main className={styles.content}>{children}</main>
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
