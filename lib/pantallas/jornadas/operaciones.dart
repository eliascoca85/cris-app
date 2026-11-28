import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/cantidades.dart';
import '../../widgets/comunes.dart';

/// Existencias de un almacén como opciones para cargar (solo productos con saldo).
Future<List<OpcionProducto>> opcionesAlmacen(BuildContext context, String? almacenId) async {
  // El vendedor no ve inventario: usa la consulta de autoapertura (solo producto vigente)
  if (usuarioDe(context).autoservicio) {
    final r = await apiDe(context).get('/jornadas/autoapertura', {'almacenId': almacenId}) as Map<String, dynamic>;
    return [
      for (final p in (r['productos'] as List).cast<Map<String, dynamic>>())
        OpcionProducto(id: p['productoId'] as String, nombre: '${p['nombre']}', disponible: aInt(p['paquetes'])),
    ];
  }
  final r = await apiDe(context).get('/inventario/existencias', {'almacenId': almacenId}) as List;
  return [
    for (final p in r.cast<Map<String, dynamic>>())
      if (aInt(p['paquetes']) > 0)
        OpcionProducto(
          id: p['productoId'] as String,
          nombre: '${p['nombre']}',
          disponible: aInt(p['paquetes']),
          detalle: aInt(p['paquetesVencidos']) > 0 ? '${p['paquetesVencidos']} vencidos' : null,
        ),
  ];
}

/// Recordatorio para el vendedor de que lo que saca solo queda pendiente de revisión.
class AvisoConfirmaAlmacen extends StatelessWidget {
  const AvisoConfirmaAlmacen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Marca.oro.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
      child: const Row(children: [
        Icon(Icons.info_outline, color: Marca.verde, size: 20),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Puede vender de inmediato. El almacén revisará y confirmará lo que saque; si no coincide, lo corrige.',
            style: TextStyle(fontSize: 13),
          ),
        ),
      ]),
    );
  }
}

/// Carga o recarga del vehículo desde el almacén de la jornada. La API decide si es carga o recarga.
class PantallaCarga extends StatefulWidget {
  const PantallaCarga({super.key, required this.jornada});

  final Map<String, dynamic> jornada;

  @override
  State<PantallaCarga> createState() => _PantallaCargaState();
}

class _PantallaCargaState extends State<PantallaCarga> {
  final _cantidades = <String, int>{};
  final _obs = TextEditingController();

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final items = itemsDe(_cantidades);
    if (items.isEmpty) return avisar(context, 'Indique al menos un producto', error: true);
    final ok = await ejecutar(
      context,
      () => apiDe(context).post('/jornadas/${widget.jornada['id']}/cargas', {
        'items': items,
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
      }),
      exito: 'Carga registrada',
    );
    if (ok != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final total = _cantidades.values.fold<int>(0, (a, b) => a + b);
    return Scaffold(
      appBar: AppBar(title: Text('Cargar ${widget.jornada['vehiculo']?['placa'] ?? ''}')),
      body: VistaAsync<List<OpcionProducto>>(
        cargar: () => opcionesAlmacen(context, widget.jornada['almacen']?['id'] as String?),
        builder: (context, opciones, _) => ListView(padding: const EdgeInsets.all(12), children: [
          Text('Desde: ${widget.jornada['almacen']?['nombre'] ?? 'almacén principal'}',
              style: const TextStyle(color: Marca.tintaSuave)),
          const SizedBox(height: 8),
          ListaCantidades(opciones: opciones, cantidades: _cantidades, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
        ]),
      ),
      bottomNavigationBar: BarraAccion(
        texto: total == 0 ? 'Cargar' : 'Cargar $total paquetes',
        icono: Icons.move_to_inbox_outlined,
        onPressed: total == 0 ? null : _guardar,
      ),
    );
  }
}

/// Pasa producto de este vehículo a otra jornada abierta.
class PantallaTransbordo extends StatefulWidget {
  const PantallaTransbordo({super.key, required this.jornada});

  final Map<String, dynamic> jornada;

  @override
  State<PantallaTransbordo> createState() => _PantallaTransbordoState();
}

class _PantallaTransbordoState extends State<PantallaTransbordo> {
  final _cantidades = <String, int>{};
  final _obs = TextEditingController();
  String? _destino;

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final ok = await ejecutar(
      context,
      () => apiDe(context).post('/jornadas/${widget.jornada['id']}/transbordos', {
        'destinoJornadaId': _destino,
        'items': itemsDe(_cantidades),
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
      }),
      exito: 'Transbordo registrado',
    );
    if (ok != null && mounted) Navigator.pop(context, true);
  }

  /// Stock actual del vehículo que recibe (null = sin elegir; Future en curso al cambiar).
  Future<List<Map<String, dynamic>>>? _stockDestino;

  Future<List<Map<String, dynamic>>> _stockDe(String jornadaId) async {
    final r = await apiDe(context).get('/jornadas/$jornadaId/stock') as List;
    return r.cast<Map<String, dynamic>>().where((s) => aInt(s['paquetes']) > 0).toList();
  }

  void _elegirDestino(String? id) {
    setState(() {
      _destino = id;
      _stockDestino = id == null ? null : _stockDe(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = _cantidades.values.fold<int>(0, (a, b) => a + b);
    final placaOrigen = '${widget.jornada['vehiculo']?['placa'] ?? 'este vehículo'}';
    return Scaffold(
      appBar: AppBar(title: Text('Transbordo desde $placaOrigen')),
      body: VistaAsync<(List<Map<String, dynamic>>, List<Map<String, dynamic>>)>(
        cargar: () async {
          final api = apiDe(context);
          final r = await Future.wait([
            api.get('/jornadas', {'estado': 'ABIERTA', 'porPagina': 100}),
            // Stock fresco del vehículo que entrega (puede haber vendido desde que abrió la jornada)
            _stockDe(widget.jornada['id'] as String),
          ]);
          final destinos = ((r[0] as Map<String, dynamic>)['datos'] as List)
              .cast<Map<String, dynamic>>()
              .where((j) => j['id'] != widget.jornada['id'])
              .toList();
          return (destinos, r[1] as List<Map<String, dynamic>>);
        },
        builder: (context, datos, _) {
          final (destinos, stockOrigen) = datos;
          if (destinos.isEmpty) {
            return const Mensaje(icono: Icons.swap_horiz, texto: 'No hay otra jornada abierta para recibir el producto.');
          }
          final totalOrigen = stockOrigen.fold<int>(0, (a, s) => a + aInt(s['paquetes']));
          final destino = destinos.where((d) => d['id'] == _destino).firstOrNull;
          return ListView(padding: const EdgeInsets.all(12), children: [
            DropdownButtonFormField<String>(
              initialValue: _destino,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Vehículo que recibe'),
              items: [
                for (final d in destinos)
                  DropdownMenuItem(
                    value: d['id'] as String,
                    child: Text('${d['vehiculo']?['placa']} · ${d['vendedor']?['nombre']}', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _elegirDestino,
            ),
            if (_stockDestino != null) ...[
              const SizedBox(height: 10),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _stockDestino,
                builder: (context, snap) => _ResumenDestino(
                  placa: '${destino?['vehiculo']?['placa'] ?? ''}',
                  stock: snap.data,
                  error: snap.hasError,
                  pasando: _cantidades,
                  nombres: {for (final s in stockOrigen) s['productoId'] as String: '${s['producto']}'},
                ),
              ),
            ],
            Titulo('Producto a pasar · $totalOrigen paq. disponibles en $placaOrigen'),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _stockDestino,
              builder: (context, snap) {
                final enDestino = {
                  for (final s in snap.data ?? const <Map<String, dynamic>>[]) s['productoId'] as String: aInt(s['paquetes']),
                };
                return ListaCantidades(
                  opciones: [
                    for (final s in stockOrigen)
                      OpcionProducto(
                        id: s['productoId'] as String,
                        nombre: '${s['producto']}',
                        disponible: aInt(s['paquetes']),
                        detalle: snap.hasData ? 'Destino tiene ${enDestino[s['productoId']] ?? 0}' : null,
                      ),
                  ],
                  cantidades: _cantidades,
                  onChanged: () => setState(() {}),
                );
              },
            ),
            const SizedBox(height: 8),
            TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
          ]);
        },
      ),
      bottomNavigationBar: BarraAccion(
        texto: 'Transbordar${total > 0 ? ' $total paquetes' : ''}',
        icono: Icons.swap_horiz,
        onPressed: total == 0 || _destino == null ? null : _guardar,
      ),
    );
  }
}

/// Presentaciones que ya lleva el vehículo que recibe y cómo queda tras el transbordo.
class _ResumenDestino extends StatelessWidget {
  const _ResumenDestino({
    required this.placa,
    required this.stock,
    required this.error,
    required this.pasando,
    required this.nombres,
  });

  final String placa;
  final List<Map<String, dynamic>>? stock;
  final bool error;
  final Map<String, int> pasando;
  final Map<String, String> nombres;

  @override
  Widget build(BuildContext context) {
    const suave = TextStyle(fontSize: 12.5, color: Marca.tintaSuave);
    final Widget cuerpo;
    if (error) {
      cuerpo = const Text('No se pudo cargar el stock del vehículo que recibe.', style: suave);
    } else if (stock == null) {
      cuerpo = const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    } else {
      final actual = {for (final s in stock!) s['productoId'] as String: aInt(s['paquetes'])};
      final nombre = {
        ...nombres,
        for (final s in stock!) s['productoId'] as String: '${s['producto']}',
      };
      // Lo que ya tiene, más lo nuevo que le va a llegar
      final ids = {...actual.keys, ...pasando.keys.where((k) => (pasando[k] ?? 0) > 0)};
      final totalActual = actual.values.fold<int>(0, (a, b) => a + b);
      final totalPasa = pasando.values.fold<int>(0, (a, b) => a + b);
      cuerpo = ids.isEmpty
          ? const Text('El vehículo va vacío.', style: suave)
          : Column(children: [
              for (final id in ids)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(child: Text(nombre[id] ?? '—', style: const TextStyle(fontSize: 14))),
                    Text('${actual[id] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    if ((pasando[id] ?? 0) > 0) ...[
                      Text('  +${pasando[id]}', style: const TextStyle(color: Marca.oro, fontWeight: FontWeight.w700)),
                      Text(
                        '  → ${(actual[id] ?? 0) + pasando[id]!}',
                        style: const TextStyle(color: Marca.verde, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ]),
                ),
              const Divider(height: 14),
              Row(children: [
                const Expanded(child: Text('Total', style: TextStyle(fontWeight: FontWeight.w700))),
                Text(
                  totalPasa > 0 ? '$totalActual → ${totalActual + totalPasa} paq.' : '$totalActual paq.',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: Marca.verde),
                ),
              ]),
            ]);
    }
    return Bloque(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.local_shipping_outlined, size: 18, color: Marca.verde),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Lleva ahora ${placa.isEmpty ? 'el vehículo que recibe' : placa}',
              style: const TextStyle(fontWeight: FontWeight.w700, color: Marca.verde),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        cuerpo,
      ]),
    );
  }
}

/// Cambia el vehículo de la jornada (avería, etc.). El producto pasa al vehículo nuevo.
Future<bool> cambiarVehiculo(BuildContext context, Map<String, dynamic> jornada) async {
  final api = apiDe(context);
  final vehiculos = await ejecutar(context, () async {
    final r = await api.get('/vehiculos', {'activo': true}) as List;
    return r.cast<Map<String, dynamic>>().where((v) => v['jornadaAbierta'] == null).toList();
  });
  if (vehiculos == null || !context.mounted) return false;
  if (vehiculos.isEmpty) {
    avisar(context, 'No hay vehículos libres', error: true);
    return false;
  }
  String? elegido;
  final motivo = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('Cambiar vehículo'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            initialValue: elegido,
            decoration: const InputDecoration(labelText: 'Vehículo nuevo'),
            items: [for (final v in vehiculos) DropdownMenuItem(value: v['id'] as String, child: Text('${v['placa']}'))],
            onChanged: (v) => set(() => elegido = v),
          ),
          const SizedBox(height: 12),
          TextField(controller: motivo, decoration: const InputDecoration(labelText: 'Motivo (opcional)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: elegido == null ? null : () => Navigator.pop(c, true), child: const Text('Cambiar')),
        ],
      ),
    ),
  );
  final texto = motivo.text.trim();
  if (ok != true || !context.mounted) return false;
  final r = await ejecutar(
    context,
    () => api.post('/jornadas/${jornada['id']}/vehiculo', {'vehiculoId': elegido, if (texto.isNotEmpty) 'motivo': texto}),
    exito: 'Vehículo cambiado',
  );
  return r != null;
}
