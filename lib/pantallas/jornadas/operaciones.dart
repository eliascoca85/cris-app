import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/cantidades.dart';
import '../../widgets/comunes.dart';

/// Existencias de un almacén como opciones para cargar (solo productos con saldo).
Future<List<OpcionProducto>> opcionesAlmacen(BuildContext context, String? almacenId) async {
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

  @override
  Widget build(BuildContext context) {
    final stock = (widget.jornada['stock'] as List? ?? const []).cast<Map<String, dynamic>>();
    final opciones = [
      for (final s in stock)
        if (aInt(s['paquetes']) > 0) OpcionProducto(id: s['productoId'] as String, nombre: '${s['producto']}', disponible: aInt(s['paquetes'])),
    ];
    final total = _cantidades.values.fold<int>(0, (a, b) => a + b);
    return Scaffold(
      appBar: AppBar(title: const Text('Transbordo')),
      body: VistaAsync<List<Map<String, dynamic>>>(
        cargar: () async {
          final r = await apiDe(context).get('/jornadas', {'estado': 'ABIERTA', 'porPagina': 100}) as Map<String, dynamic>;
          return (r['datos'] as List).cast<Map<String, dynamic>>().where((j) => j['id'] != widget.jornada['id']).toList();
        },
        builder: (context, destinos, _) {
          if (destinos.isEmpty) {
            return const Mensaje(icono: Icons.swap_horiz, texto: 'No hay otra jornada abierta para recibir el producto.');
          }
          return ListView(padding: const EdgeInsets.all(12), children: [
            DropdownButtonFormField<String>(
              initialValue: _destino,
              decoration: const InputDecoration(labelText: 'Vehículo que recibe'),
              items: [
                for (final d in destinos)
                  DropdownMenuItem(value: d['id'] as String, child: Text('${d['vehiculo']?['placa']} · ${d['vendedor']?['nombre']}')),
              ],
              onChanged: (v) => setState(() => _destino = v),
            ),
            const Titulo('Producto a pasar'),
            ListaCantidades(opciones: opciones, cantidades: _cantidades, onChanged: () => setState(() {})),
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
