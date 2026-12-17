"use client";

import { AlertTriangle, Container, CreditCard, Factory, Route, ShoppingCart } from "lucide-react";
import Link from "next/link";
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { Aviso, Cargando, Encabezado, Insignia, Kpi, MensajeError, Tabla, Tarjeta } from "@/components/ui";
import { bs, dia, num } from "@/lib/cliente/formato";
import { useDatos, usePermiso } from "@/lib/cliente/hooks";
import type { VistaGranel } from "@/lib/granel";

interface Indicadores {
  hoy: string;
  ventas: {
    hoy: { monto: number; cantidad: number };
    ayer: { monto: number; cantidad: number };
    semana: { monto: number; cantidad: number };
    serie: { dia: string; monto: number; cantidad: number }[];
  };
  produccionHoy: { producciones: number; paquetes: number; litros: number };
  stock: { productoId: string; nombre: string; paquetes: number; unidades: number; stockBajo: boolean }[];
  granel: {
    vista: VistaGranel;
    depositos: number;
    llenos: number;
    enUso: number;
    vencidos: { cantidad: number; vista: VistaGranel };
    porVencer: { cantidad: number; vista: VistaGranel };
  };
  jornadasAbiertas: { id: string; fecha: string; vehiculo: { placa: string }; vendedor: { nombre: string } }[];
  qrPendientes: { cantidad: number; monto: number };
  ajustesPendientes: number;
}

interface Alerta {
  tipo: string;
  nivel: "ALTA" | "MEDIA";
  mensaje: string;
  entidadId?: string;
}

const ENLACE_ALERTA: Record<string, (id?: string) => string> = {
  STOCK_BAJO: () => "/panel/inventario",
  POR_VENCER: () => "/panel/inventario?vista=lotes",
  VENCIDO: () => "/panel/inventario?vista=lotes",
  INSUMO_BAJO: (id) => (id ? `/panel/insumos/${id}` : "/panel/insumos"),
  TURRIL_POR_VENCER: (id) => (id ? `/panel/granel/${id}` : "/panel/granel"),
  TURRIL_VENCIDO: (id) => (id ? `/panel/granel/${id}` : "/panel/granel"),
  QR_PENDIENTE: () => "/panel/cobros",
  AJUSTE_PENDIENTE: () => "/panel/inventario?vista=ajustes",
  JORNADA_ANTIGUA: (id) => (id ? `/panel/jornadas/${id}` : "/panel/jornadas"),
};

export default function Panel() {
  const puede = usePermiso();
  const { data: d, error, isLoading } = useDatos<Indicadores>(puede("dashboard.ver") ? "/dashboard" : null);
  const { data: alertas } = useDatos<Alerta[]>(puede("dashboard.ver") ? "/dashboard/alertas" : null);

  if (!puede("dashboard.ver")) return <Aviso>Use el menú lateral para navegar.</Aviso>;
  if (isLoading) return <Cargando />;
  if (error || !d) return <MensajeError error={error} />;

  const variacion = d.ventas.ayer.monto ? ((d.ventas.hoy.monto - d.ventas.ayer.monto) / d.ventas.ayer.monto) * 100 : null;

  return (
    <>
      <Encabezado titulo="Panel principal" descripcion={`Resumen al ${dia(d.hoy)}`} />

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <Kpi
          titulo="Ventas de hoy"
          valor={bs(d.ventas.hoy.monto)}
          icono={<ShoppingCart className="size-4" />}
          tono="verde"
          detalle={`${d.ventas.hoy.cantidad} ventas · ${variacion === null ? "sin ventas ayer" : `${variacion >= 0 ? "+" : ""}${num(variacion, 1)} % vs. ayer`}`}
        />
        <Kpi titulo="Últimos 7 días" valor={bs(d.ventas.semana.monto)} detalle={`${d.ventas.semana.cantidad} ventas`} icono={<ShoppingCart className="size-4" />} tono="azul" />
        <Kpi
          titulo="Producción de hoy"
          valor={`${d.produccionHoy.paquetes} paq.`}
          detalle={`${d.produccionHoy.producciones} producciones · ${num(d.produccionHoy.litros)} L envasados`}
          icono={<Factory className="size-4" />}
          tono="ambar"
        />
        <Kpi
          titulo="Aceite a granel"
          valor={<span className="text-lg">{d.granel.vista.texto}</span>}
          detalle={`${d.granel.llenos} llenos · ${d.granel.enUso} en uso`}
          icono={<Container className="size-4" />}
          tono="violeta"
        />
      </div>

      <div className="mt-4 grid grid-cols-1 gap-4 lg:grid-cols-3">
        <Tarjeta titulo="Ventas de los últimos 7 días" className="lg:col-span-2">
          <div className="h-64">
            <ResponsiveContainer>
              <BarChart data={d.ventas.serie.map((s) => ({ ...s, etiqueta: dia(s.dia).slice(0, 5) }))}>
                <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#e7e5e4" />
                <XAxis dataKey="etiqueta" tick={{ fontSize: 12 }} />
                <YAxis tick={{ fontSize: 12 }} width={60} />
                <Tooltip formatter={(v) => bs(Number(v))} labelFormatter={(l) => `Día ${l}`} />
                <Bar dataKey="monto" name="Ventas" fill="#d97706" radius={[4, 4, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </Tarjeta>

        <Tarjeta titulo={<span className="flex items-center gap-1.5"><AlertTriangle className="size-4 text-amber-600" /> Alertas</span>}>
          {!alertas?.length ? (
            <p className="text-sm text-stone-500">Sin alertas.</p>
          ) : (
            <ul className="flex max-h-64 flex-col gap-2 overflow-y-auto">
              {alertas.map((a, i) => (
                <li key={i}>
                  <Link href={ENLACE_ALERTA[a.tipo]?.(a.entidadId) ?? "/panel"} className="flex items-start gap-2 rounded-lg p-1.5 text-sm hover:bg-stone-50">
                    <Insignia tono={a.nivel === "ALTA" ? "rojo" : "ambar"}>{a.nivel === "ALTA" ? "Alta" : "Media"}</Insignia>
                    <span className="text-stone-700">{a.mensaje}</span>
                  </Link>
                </li>
              ))}
            </ul>
          )}
        </Tarjeta>
      </div>

      <div className="mt-4 grid grid-cols-1 gap-4 lg:grid-cols-3">
        <Tarjeta titulo="Stock de producto terminado" sinPadding className="lg:col-span-2">
          <Tabla
            filas={d.stock}
            clave={(f) => f.productoId}
            columnas={[
              { titulo: "Producto", celda: (f) => f.nombre },
              { titulo: "Paquetes", derecha: true, celda: (f) => num(f.paquetes, 0) },
              { titulo: "Unidades", derecha: true, celda: (f) => num(f.unidades, 0) },
              { titulo: "", celda: (f) => (f.stockBajo ? <Insignia tono="rojo">Stock bajo</Insignia> : <Insignia tono="verde">OK</Insignia>) },
            ]}
          />
        </Tarjeta>

        <div className="flex flex-col gap-4">
          <Tarjeta titulo={<span className="flex items-center gap-1.5"><Route className="size-4" /> Jornadas abiertas</span>}>
            {!d.jornadasAbiertas.length ? (
              <p className="text-sm text-stone-500">Ninguna.</p>
            ) : (
              <ul className="flex flex-col gap-1 text-sm">
                {d.jornadasAbiertas.map((j) => (
                  <li key={j.id}>
                    <Link href={`/panel/jornadas/${j.id}`} className="flex justify-between rounded p-1 hover:bg-stone-50">
                      <span>{j.vendedor.nombre}</span>
                      <span className="text-stone-500">
                        {j.vehiculo.placa} · {dia(j.fecha)}
                      </span>
                    </Link>
                  </li>
                ))}
              </ul>
            )}
          </Tarjeta>
          <Tarjeta titulo="Pendientes">
            <ul className="flex flex-col gap-2 text-sm">
              <li>
                <Link href="/panel/cobros" className="flex items-center justify-between hover:underline">
                  <span className="flex items-center gap-1.5">
                    <CreditCard className="size-4 text-stone-400" /> Pagos QR por verificar
                  </span>
                  <span className="font-medium">
                    {d.qrPendientes.cantidad} · {bs(d.qrPendientes.monto)}
                  </span>
                </Link>
              </li>
              <li>
                <Link href="/panel/inventario?vista=ajustes" className="flex items-center justify-between hover:underline">
                  <span>Ajustes por aprobar</span>
                  <span className="font-medium">{d.ajustesPendientes}</span>
                </Link>
              </li>
              <li className="flex items-center justify-between">
                <span>Turriles vencidos / por vencer</span>
                <span className="font-medium">
                  {d.granel.vencidos.cantidad} / {d.granel.porVencer.cantidad}
                </span>
              </li>
            </ul>
          </Tarjeta>
        </div>
      </div>
    </>
  );
}
