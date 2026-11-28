import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';
import '../ventas/ventas.dart';
import 'abrir_jornada.dart';
import 'cierre.dart';
import 'confirmar_carga.dart';
import 'operaciones.dart';

/// Jornadas abiertas del vendedor (null = aún no se consultó). El menú la usa para mostrar
/// «Vender», la venta por voz y «Cerrar jornada» solo cuando tiene una.
final misJornadasAbiertas = ValueNotifier<List<Map<String, dynamic>>?>(null);

/// Consulta las jornadas abiertas del vendedor y actualiza [misJornadasAbiertas].
Future<List<Map<String, dynamic>>> cargarMisJornadas(BuildContext context) async {
  final r = await apiDe(context).get('/jornadas', {'estado': 'ABIERTA', 'porPagina': 10}) as Map<String, dynamic>;
  final lista = (r['datos'] as List).cast<Map<String, dynamic>>();
  misJornadasAbiertas.value = lista;
  return lista;
}

/// Pestaña de jornadas. El vendedor ve directamente su jornada abierta;
/// el administrador o almacenero ve la lista y puede abrir jornadas.
class PestanaJornadas extends StatefulWidget {
  const PestanaJornadas({super.key});

  @override
  State<PestanaJornadas> createState() => _PestanaJornadasState();
}

class _PestanaJornadasState extends State<PestanaJornadas> {
  final _vista = GlobalKey<VistaAsyncState<Map<String, dynamic>>>();
  String _estado = 'ABIERTA';

  /// Cambia para recargar la jornada del vendedor (p. ej. cuando el encargado abre la suya).
  int _version = 0;

  Future<Map<String, dynamic>> _cargar() async =>
      await apiDe(context).get('/jornadas', {'estado': _estado, 'porPagina': 50}) as Map<String, dynamic>;

  void _filtrar(String e) {
    setState(() => _estado = e);
    _vista.currentState?.recargar();
  }

  Future<void> _abrir() async {
    final id = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const AbrirJornada()));
    if (id == null || !mounted) return;
    _vista.currentState?.recargar();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => DetalleJornada(id: id)));
    _vista.currentState?.recargar();
  }

  @override
  Widget build(BuildContext context) {
    final u = usuarioDe(context);
    if (u.esVendedor) {
      if (!u.autoservicio) return const _MiJornada();
      // El encargado abre la suya o la de otro vendedor
      return Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            final id = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const AbrirJornada()));
            if (id != null && mounted) setState(() => _version++);
          },
          icon: const Icon(Icons.add),
          label: const Text('Abrir jornada'),
        ),
        body: _MiJornada(key: ValueKey(_version)),
      );
    }

    return Scaffold(
      floatingActionButton: u.puede('jornadas.gestionar')
          ? FloatingActionButton.extended(onPressed: _abrir, icon: const Icon(Icons.add), label: const Text('Abrir jornada'))
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ABIERTA', label: Text('Abiertas')),
                ButtonSegment(value: 'CERRADA', label: Text('Cerradas')),
              ],
              selected: {_estado},
              onSelectionChanged: (s) => _filtrar(s.first),
            ),
          ),
          Expanded(
            child: VistaAsync<Map<String, dynamic>>(
              key: _vista,
              cargar: _cargar,
              builder: (context, datos, recargar) {
                final lista = (datos['datos'] as List).cast<Map<String, dynamic>>();
                if (lista.isEmpty) {
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: AvisoPorConfirmar(alConfirmar: recargar),
                      ),
                      Expanded(
                        child: Mensaje(
                          icono: Icons.local_shipping_outlined,
                          texto: _estado == 'ABIERTA' ? 'No hay jornadas abiertas.' : 'No hay jornadas cerradas.',
                        ),
                      ),
                    ],
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  children: [
                    AvisoPorConfirmar(margen: const EdgeInsets.only(bottom: 8), alConfirmar: recargar),
                    for (final j in lista)
                      TarjetaJornada(
                        jornada: j,
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => DetalleJornada(id: j['id'] as String)));
                          recargar();
                        },
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class TarjetaJornada extends StatelessWidget {
  const TarjetaJornada({super.key, required this.jornada, this.onTap});

  final Map<String, dynamic> jornada;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final j = jornada;
    final estado = '${j['estado']}';
    final ventas = aInt((j['_count'] as Map?)?['ventas']);
    final porConfirmar = aInt((j['_count'] as Map?)?['movimientos']) > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloque(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Marca.oro.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.local_shipping_outlined, color: Marca.verde),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${j['vehiculo']?['placa'] ?? '—'} · ${j['vendedor']?['nombre'] ?? '—'}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${dia(j['fecha'])} · $ventas venta${ventas == 1 ? '' : 's'}',
                    style: const TextStyle(color: Marca.tintaSuave, fontSize: 13),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Etiqueta(
                  estado == 'ABIERTA'
                      ? 'Abierta'
                      : estado == 'CERRADA'
                      ? 'Cerrada'
                      : 'Anulada',
                  color: Etiqueta.deEstado(estado),
                ),
                if (porConfirmar) ...[const SizedBox(height: 4), const Etiqueta('Por confirmar', color: Marca.oro)],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Vendedor: su jornada abierta (normalmente una) o el aviso de que no tiene.
class _MiJornada extends StatefulWidget {
  const _MiJornada({super.key});

  @override
  State<_MiJornada> createState() => _MiJornadaState();
}

class _MiJornadaState extends State<_MiJornada> {
  @override
  Widget build(BuildContext context) {
    return VistaAsync<List<Map<String, dynamic>>>(
      cargar: () => cargarMisJornadas(context),
      builder: (context, lista, recargar) {
        if (lista.isEmpty) {
          final encargado = usuarioDe(context).autoservicio;
          return Mensaje(
            icono: Icons.local_shipping_outlined,
            texto: encargado
                ? 'No tiene una jornada abierta.\nComo encargado, puede abrir la suya o la de otro vendedor.'
                : 'No tiene una jornada abierta.\nEl almacén o el encargado la abre al cargar su vehículo.',
            accion: OutlinedButton.icon(onPressed: recargar, icon: const Icon(Icons.refresh), label: const Text('Actualizar')),
          );
        }
        if (lista.length == 1) return CuerpoJornada(id: lista.first['id'] as String, alCambiar: recargar);
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final j in lista)
              TarjetaJornada(
                jornada: j,
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => DetalleJornada(id: j['id'] as String)));
                  recargar();
                },
              ),
          ],
        );
      },
    );
  }
}

class DetalleJornada extends StatelessWidget {
  const DetalleJornada({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Jornada')),
      body: CuerpoJornada(id: id),
    );
  }
}

/// Detalle de una jornada con sus acciones: vender, cargar, transbordar, cambiar vehículo y cerrar.
class CuerpoJornada extends StatefulWidget {
  const CuerpoJornada({super.key, required this.id, this.alCambiar});

  final String id;

  /// Avisa cuando la jornada cambia de estado (p. ej. al cerrarla).
  final VoidCallback? alCambiar;

  @override
  State<CuerpoJornada> createState() => _CuerpoJornadaState();
}

class _CuerpoJornadaState extends State<CuerpoJornada> {
  final _vista = GlobalKey<VistaAsyncState<Map<String, dynamic>>>();

  Future<void> _ir(Widget pantalla, {bool cambiaEstado = false}) async {
    final r = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => pantalla));
    if (!mounted) return;
    _vista.currentState?.recargar();
    if (r == true && cambiaEstado) widget.alCambiar?.call();
  }

  @override
  Widget build(BuildContext context) {
    final u = usuarioDe(context);
    return VistaAsync<Map<String, dynamic>>(
      key: _vista,
      cargar: () async => await apiDe(context).get('/jornadas/${widget.id}') as Map<String, dynamic>,
      builder: (context, j, recargar) {
        final abierta = j['estado'] == 'ABIERTA';
        final propia = j['vendedorId'] == u.id;
        final puedeVender = abierta && u.puede('ventas.crear') && (propia || u.puede('operaciones.a_nombre_de'));
        final gestionar = abierta && u.puede('jornadas.gestionar');
        // El vendedor la cierra desde el botón «Jornada» del menú inferior
        final puedeCerrar = abierta && !u.esVendedor && (u.puede('jornadas.cerrar') || (propia && u.puede('jornadas.cerrar_propia')));
        final pendiente = (j['cargasPorConfirmar'] as Map?)?.cast<String, dynamic>() ?? const {};
        final paqPendientes = aInt(pendiente['paquetes']);
        final stock = (j['stock'] as List? ?? const []).cast<Map<String, dynamic>>().where((s) => aInt(s['paquetes']) > 0).toList();
        final productos = (j['productos'] as List? ?? const []).cast<Map<String, dynamic>>();
        final ventas = (j['ventas'] as List? ?? const []).cast<Map<String, dynamic>>();
        final dinero = (j['dinero'] as Map?)?.cast<String, dynamic>() ?? const {};
        final totalPaquetes = stock.fold<int>(0, (a, s) => a + aInt(s['paquetes']));

        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
          children: [
            Bloque(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${j['vehiculo']?['placa'] ?? '—'}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Marca.verde),
                        ),
                      ),
                      Etiqueta(abierta ? 'Abierta' : '${j['estado']}'.toLowerCase(), color: Etiqueta.deEstado('${j['estado']}')),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${j['vendedor']?['nombre'] ?? '—'} · ${dia(j['fecha'])}', style: const TextStyle(color: Marca.tintaSuave)),
                  if (j['almacen'] != null)
                    Text('Sale de: ${j['almacen']['nombre']}', style: const TextStyle(color: Marca.tintaSuave, fontSize: 13)),
                ],
              ),
            ),
            if (paqPendientes > 0) ...[
              const SizedBox(height: 8),
              _AvisoPendiente(
                items: (pendiente['items'] as List? ?? const []).cast<Map<String, dynamic>>(),
                paquetes: paqPendientes,
                onRevisar: u.puede('jornadas.gestionar') ? () => _ir(PantallaConfirmarCarga(jornadaId: widget.id)) : null,
              ),
            ],
            if (puedeVender) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                      onPressed: () => _ir(NuevaVenta(jornadaId: widget.id)),
                      icon: const Icon(Icons.add_shopping_cart),
                      label: const Text('Nueva venta', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size(96, 54), backgroundColor: Marca.verdeSuave),
                    onPressed: () => _ir(NuevaVenta(jornadaId: widget.id, abrirVozDirecto: true)),
                    icon: const Icon(Icons.mic, color: Marca.verde, size: 24),
                    label: const Text(
                      'Por voz',
                      style: TextStyle(fontWeight: FontWeight.w700, color: Marca.verde),
                    ),
                  ),
                ],
              ),
            ],
            if (gestionar || puedeCerrar) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (gestionar)
                    OutlinedButton.icon(
                      onPressed: () => _ir(PantallaCarga(jornada: j)),
                      icon: const Icon(Icons.move_to_inbox_outlined),
                      label: const Text('Cargar'),
                    ),
                  if (gestionar)
                    OutlinedButton.icon(
                      onPressed: stock.isEmpty ? null : () => _ir(PantallaTransbordo(jornada: j)),
                      icon: const Icon(Icons.swap_horiz),
                      label: const Text('Transbordo'),
                    ),
                  if (gestionar)
                    OutlinedButton.icon(
                      onPressed: () async {
                        if (await cambiarVehiculo(context, j) && mounted) recargar();
                      },
                      icon: const Icon(Icons.car_repair_outlined),
                      label: const Text('Cambiar vehículo'),
                    ),
                  if (puedeCerrar)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Marca.tomate, foregroundColor: Colors.white),
                      onPressed: () => _ir(CierreJornada(id: widget.id), cambiaEstado: true),
                      icon: const Icon(Icons.lock_outline),
                      label: const Text('Cerrar jornada'),
                    ),
                ],
              ),
            ],
            const Titulo('Resumen de jornada'),
            LayoutBuilder(
              builder: (context, constraints) {
                final ancho = constraints.maxWidth;
                final dosColumnas = ancho >= 520 && MediaQuery.textScalerOf(context).scale(14) <= 20;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: dosColumnas ? (ancho - 12) / 2 : ancho,
                      child: Indicador(etiqueta: 'Vendido', valor: bs(dinero['totalVendido']), icono: Icons.payments_outlined),
                    ),
                    SizedBox(
                      width: dosColumnas ? (ancho - 12) / 2 : ancho,
                      child: Indicador(
                        etiqueta: 'En el vehículo',
                        valor: '$totalPaquetes paq.',
                        icono: Icons.local_shipping_outlined,
                        color: Marca.oro,
                      ),
                    ),
                  ],
                );
              },
            ),
            const Titulo('Dinero'),
            Bloque(
              child: Column(
                children: [
                  Dato('Efectivo cobrado', bs(dinero['efectivo'])),
                  Dato('QR verificado', bs(dinero['qrVerificado'])),
                  if (aNum(dinero['devueltoQr']) > 0) Dato('QR devuelto al cliente', bs(dinero['devueltoQr']), color: Marca.tomate),
                ],
              ),
            ),
            if (aNum(dinero['qrPendiente']) > 0) ...[
              const SizedBox(height: 12),
              Indicador(etiqueta: 'QR por verificar', valor: bs(dinero['qrPendiente']), icono: Icons.qr_code_2_rounded, color: Marca.oro),
            ],
            const Titulo('Productos en el vehículo'),
            if (stock.isEmpty)
              const Bloque(
                child: Text('El vehículo está vacío.', style: TextStyle(color: Marca.tintaSuave)),
              )
            else
              Bloque(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(children: [for (final s in stock) Dato('${s['producto']}', '${s['paquetes']} paq.')]),
              ),
            if (productos.isNotEmpty) ...[
              const Titulo('Movimiento por producto'),
              Bloque(padding: const EdgeInsets.all(12), child: _TablaProductos(productos)),
            ],
            Titulo('Ventas (${ventas.length})'),
            if (ventas.isEmpty)
              const Bloque(
                child: Text('Todavía no hay ventas.', style: TextStyle(color: Marca.tintaSuave)),
              )
            else
              for (final (i, g) in _porFecha(ventas).indexed)
                _GrupoVentas(
                  key: ValueKey(g.fecha),
                  fecha: g.fecha,
                  ventas: g.ventas,
                  abierto: i == 0,
                  onTap: (v) => _ir(DetalleVenta(id: v['id'] as String)),
                ),
          ],
        );
      },
    );
  }
}

/// Agrupa las ventas por día (el más reciente primero; dentro del día, la última arriba).
List<({String fecha, List<Map<String, dynamic>> ventas})> _porFecha(List<Map<String, dynamic>> ventas) {
  final grupos = <String, List<Map<String, dynamic>>>{};
  final orden = [...ventas]..sort((a, b) => '${b['fecha']}'.compareTo('${a['fecha']}'));
  for (final v in orden) {
    grupos.putIfAbsent(dia(v['fecha']), () => []).add(v);
  }
  return [for (final e in grupos.entries) (fecha: e.key, ventas: e.value)];
}

/// Un día de ventas plegable, para no saturar la pantalla.
class _GrupoVentas extends StatelessWidget {
  const _GrupoVentas({super.key, required this.fecha, required this.ventas, required this.abierto, required this.onTap});

  final String fecha;
  final List<Map<String, dynamic>> ventas;
  final bool abierto;
  final void Function(Map<String, dynamic> venta) onTap;

  @override
  Widget build(BuildContext context) {
    final validas = ventas.where((v) => v['estado'] != 'ANULADA');
    final total = validas.fold<double>(0, (a, v) => a + aNum(v['total']));
    final n = ventas.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloque(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: abierto,
            shape: const Border(),
            collapsedShape: const Border(),
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            leading: const Icon(Icons.calendar_today_outlined, color: Marca.verde, size: 20),
            title: Text(fecha, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('$n venta${n == 1 ? '' : 's'} · ${bs(total)}', style: const TextStyle(color: Marca.tintaSuave, fontSize: 13)),
            children: [for (final v in ventas) TarjetaVenta(venta: v, onTap: () => onTap(v))],
          ),
        ),
      ),
    );
  }
}

/// Lo que sacó el vendedor y el almacén aún no revisó.
class _AvisoPendiente extends StatelessWidget {
  const _AvisoPendiente({required this.items, required this.paquetes, this.onRevisar});

  final List<Map<String, dynamic>> items;
  final int paquetes;

  /// Solo para quien gestiona jornadas (almacén o encargado).
  final VoidCallback? onRevisar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Marca.oro.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.fact_check_outlined, color: Marca.verde),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  onRevisar != null ? '$paquetes paq. sacados por el vendedor, por confirmar' : 'El almacén aún no confirma $paquetes paq.',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final i in items) Text('• ${i['producto']}: ${i['paquetes']} paq.', style: const TextStyle(fontSize: 13.5)),
          if (onRevisar != null) ...[
            const SizedBox(height: 10),
            FilledButton.icon(onPressed: onRevisar, icon: const Icon(Icons.fact_check_outlined), label: const Text('Revisar y confirmar')),
          ],
        ],
      ),
    );
  }
}

class _TablaProductos extends StatelessWidget {
  const _TablaProductos(this.filas);

  final List<Map<String, dynamic>> filas;

  @override
  Widget build(BuildContext context) {
    const cab = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Marca.tintaSuave);
    Widget celda(String t, {TextStyle? estilo, TextAlign alin = TextAlign.right}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(t, textAlign: alin, style: estilo),
    );
    return Table(
      columnWidths: const {0: FlexColumnWidth(2.4), 1: FlexColumnWidth(), 2: FlexColumnWidth(), 3: FlexColumnWidth()},
      children: [
        TableRow(
          children: [
            celda('Producto', estilo: cab, alin: TextAlign.left),
            celda('Cargado', estilo: cab),
            celda('Vendido', estilo: cab),
            celda('Queda', estilo: cab),
          ],
        ),
        for (final p in filas)
          TableRow(
            children: [
              celda('${p['producto']}', alin: TextAlign.left),
              celda(
                '${aInt(p['saldoAnterior']) + aInt(p['carga']) + aInt(p['recarga']) + aInt(p['transbordoEntrada']) - aInt(p['transbordoSalida'])}',
              ),
              celda('${aInt(p['vendido']) - aInt(p['retirado'])}'),
              celda('${p['enVehiculo'] ?? 0}', estilo: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
      ],
    );
  }
}
