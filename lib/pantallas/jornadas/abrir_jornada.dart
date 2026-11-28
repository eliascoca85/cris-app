import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/cantidades.dart';
import '../../widgets/comunes.dart';
import 'operaciones.dart';

class _Opciones {
  _Opciones(this.vehiculos, this.vendedores, this.almacenes, {this.horas = 4});

  final List<Map<String, dynamic>> vehiculos;

  /// Para el encargado, cada vendedor trae `proximaApertura` (ISO) si aún no puede abrirle otra.
  final List<Map<String, dynamic>> vendedores;
  final List<Map<String, dynamic>> almacenes;
  final int horas;

  String? proximaDe(String? vendedorId) => vendedores.where((v) => v['id'] == vendedorId).firstOrNull?['proximaApertura'] as String?;
}

/// Abre la jornada de un vendedor en un vehículo libre, con carga inicial opcional.
/// La usan el almacén y el encargado de aperturas (lo que saca el encargado lo confirma el almacén).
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
  _Opciones? _o;

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  /// Lo abre el encargado (no el almacén): lo que saca queda por confirmar.
  bool get _encargado => usuarioDe(context).autoservicio;

  /// El encargado le abrió una a este vendedor hace menos de 4 horas.
  String? get _proxima => _encargado ? _o?.proximaDe(_vendedor) : null;

  Future<_Opciones> _cargar() async {
    final api = apiDe(context);
    if (_encargado) {
      // El encargado: sin pedir permisos de inventario ni de usuarios
      final r = await api.get('/jornadas/autoapertura') as Map<String, dynamic>;
      if (!mounted) return _Opciones(const [], const [], const []);
      final o = _Opciones(
        (r['vehiculos'] as List).cast<Map<String, dynamic>>(),
        (r['vendedores'] as List? ?? const []).cast<Map<String, dynamic>>(),
        (r['almacenes'] as List).cast<Map<String, dynamic>>(),
        horas: aInt(r['horasEntreAperturas'] ?? 4),
      );
      // Por defecto, él mismo (si aún no tiene jornada)
      final yo = usuarioDe(context).id;
      _vendedor ??= o.vendedores.any((v) => v['id'] == yo) ? yo : null;
      _o = o;
      if (_almacen == null && o.almacenes.isNotEmpty) _elegirAlmacen(o.almacenes.first['id'] as String);
      return o;
    }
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
      exito: _vendedor == usuarioDe(context).id ? 'Jornada abierta: ya puede vender' : 'Jornada abierta',
    );
    if (r is Map && mounted) Navigator.pop(context, r['id'] as String);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Abrir jornada')),
      body: VistaAsync<_Opciones>(
        cargar: _cargar,
        builder: (context, o, _) => ListView(
          padding: const EdgeInsets.all(12),
          children: [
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
            if (aInt(o.vehiculos.where((v) => v['id'] == _vehiculo).firstOrNull?['paquetes']) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Este vehículo ya tiene ${aInt(o.vehiculos.firstWhere((v) => v['id'] == _vehiculo)['paquetes'])} paquetes '
                  'que quedaron de la jornada anterior: pasan a esta jornada.',
                  style: const TextStyle(color: Marca.verde, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _vendedor,
              decoration: InputDecoration(
                labelText: 'Vendedor / distribuidor',
                helperText: o.vendedores.isEmpty ? 'Todos los vendedores tienen jornada abierta' : null,
              ),
              items: [for (final u in o.vendedores) DropdownMenuItem(value: u['id'] as String, child: Text('${u['nombre']}'))],
              onChanged: (v) => setState(() => _vendedor = v),
            ),
            if (_proxima != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Ya se le abrió una jornada hace menos de ${o.horas} horas: podrá abrirle otra a las ${hora(_proxima)}. '
                  'Si la necesita antes, pídasela al almacén.',
                  style: const TextStyle(color: Marca.tomate, fontSize: 13, fontWeight: FontWeight.w600),
                ),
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
            TextField(
              controller: _obs,
              decoration: const InputDecoration(labelText: 'Observación (opcional)'),
            ),
            Titulo(_encargado ? 'Lo que saca del almacén' : 'Carga inicial (opcional)'),
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Lo que el vehículo ya traía guardado se suma solo.', style: TextStyle(color: Marca.tintaSuave, fontSize: 13)),
            ),
            if (_encargado) ...[
              const Padding(padding: EdgeInsets.only(bottom: 8), child: AvisoConfirmaAlmacen()),
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Saque todo lo que necesite ahora: después solo el almacén puede cargarle más.',
                  style: TextStyle(color: Marca.tomate, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            FutureBuilder<List<OpcionProducto>>(
              future: _productos,
              builder: (context, s) {
                if (s.hasError) return Text(textoError(s.error!), style: const TextStyle(color: Marca.tomate));
                if (!s.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return ListaCantidades(opciones: s.data!, cantidades: _cantidades, onChanged: () => setState(() {}));
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: BarraAccion(
        texto: 'Abrir jornada',
        icono: Icons.play_arrow_rounded,
        onPressed: _proxima != null || _vehiculo == null || _vendedor == null ? null : _guardar,
      ),
    );
  }
}
