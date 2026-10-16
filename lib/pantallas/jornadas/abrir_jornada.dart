import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../widgets/cantidades.dart';
import '../../widgets/comunes.dart';
import 'operaciones.dart';

class _Opciones {
  _Opciones(this.vehiculos, this.vendedores, this.almacenes);

  final List<Map<String, dynamic>> vehiculos;
  final List<Map<String, dynamic>> vendedores;
  final List<Map<String, dynamic>> almacenes;
}

/// Abre la jornada de un vendedor en un vehículo libre, con carga inicial opcional.
/// Devuelve el id de la jornada creada.
class AbrirJornada extends StatefulWidget {
  const AbrirJornada({super.key});

  @override
  State<AbrirJornada> createState() => _AbrirJornadaState();
}

class _AbrirJornadaState extends State<AbrirJornada> {
  final _cantidades = <String, int>{};
  final _obs = TextEditingController();
  String? _vehiculo;
  String? _vendedor;
  String? _almacen;
  Future<List<OpcionProducto>>? _productos;

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Future<_Opciones> _cargar() async {
    final api = apiDe(context);
    final r = await Future.wait([
      api.get('/vehiculos', {'activo': true}),
      api.get('/usuarios/opciones', {'rol': 'VENDEDOR,DISTRIBUIDOR'}),
      api.get('/almacenes'),
    ]);
    final o = _Opciones(
      (r[0] as List).cast<Map<String, dynamic>>().where((v) => v['jornadaAbierta'] == null).toList(),
      (r[1] as List).cast<Map<String, dynamic>>(),
      (r[2] as List).cast<Map<String, dynamic>>().where((a) => a['activo'] != false).toList(),
    );
    if (_almacen == null && o.almacenes.isNotEmpty) _elegirAlmacen(o.almacenes.first['id'] as String);
    return o;
  }

  void _elegirAlmacen(String? id) {
    setState(() {
      _almacen = id;
      _cantidades.clear();
      _productos = opcionesAlmacen(context, id);
    });
  }

  Future<void> _guardar() async {
    final carga = itemsDe(_cantidades);
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/jornadas', {
        'vehiculoId': _vehiculo,
        'vendedorId': _vendedor,
        'almacenId': ?_almacen,
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
        if (carga.isNotEmpty) 'carga': carga,
      }),
      exito: 'Jornada abierta',
    );
    if (r is Map && mounted) Navigator.pop(context, r['id'] as String);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Abrir jornada')),
      body: VistaAsync<_Opciones>(
        cargar: _cargar,
        builder: (context, o, _) => ListView(padding: const EdgeInsets.all(12), children: [
          DropdownButtonFormField<String>(
            initialValue: _vehiculo,
            decoration: InputDecoration(
              labelText: 'Vehículo',
              helperText: o.vehiculos.isEmpty ? 'Todos los vehículos están en ruta' : null,
            ),
            items: [
              for (final v in o.vehiculos)
                DropdownMenuItem(
                  value: v['id'] as String,
                  child: Text('${v['placa']}${(v['paquetes'] ?? 0) != 0 ? ' · lleva ${v['paquetes']} paq.' : ''}'),
                ),
            ],
            onChanged: (v) => setState(() => _vehiculo = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _vendedor,
            decoration: const InputDecoration(labelText: 'Vendedor / distribuidor'),
            items: [for (final u in o.vendedores) DropdownMenuItem(value: u['id'] as String, child: Text('${u['nombre']}'))],
            onChanged: (v) => setState(() => _vendedor = v),
          ),
          if (o.almacenes.length > 1) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _almacen,
              decoration: const InputDecoration(labelText: 'Almacén de salida'),
              items: [for (final a in o.almacenes) DropdownMenuItem(value: a['id'] as String, child: Text('${a['nombre']}'))],
              onChanged: _elegirAlmacen,
            ),
          ],
          const SizedBox(height: 12),
          TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
          const Titulo('Carga inicial (opcional)'),
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Lo que el vehículo ya traía guardado se suma solo.', style: TextStyle(color: Marca.tintaSuave, fontSize: 13)),
          ),
          FutureBuilder<List<OpcionProducto>>(
            future: _productos,
            builder: (context, s) {
              if (s.hasError) return Text(textoError(s.error!), style: const TextStyle(color: Marca.tomate));
              if (!s.hasData) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
              return ListaCantidades(opciones: s.data!, cantidades: _cantidades, onChanged: () => setState(() {}));
            },
          ),
        ]),
      ),
      bottomNavigationBar: BarraAccion(
        texto: 'Abrir jornada',
        icono: Icons.play_arrow_rounded,
        onPressed: _vehiculo == null || _vendedor == null ? null : _guardar,
      ),
    );
  }
}
