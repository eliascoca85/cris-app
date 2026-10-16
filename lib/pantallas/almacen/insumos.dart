import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

String _num(dynamic v) {
  final n = aNum(v);
  return n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2).replaceAll('.', ',');
}

String _unidad(dynamic u) => switch ('$u') {
      'U' => 'u.',
      'L' => 'L',
      final x => x.toLowerCase(),
    };

List<Map<String, dynamic>> _presentaciones(Map<String, dynamic> i) =>
    (i['presentaciones'] as List? ?? const []).cast<Map<String, dynamic>>();

// ─── Lista ───

class PantallaInsumos extends StatefulWidget {
  const PantallaInsumos({super.key});

  @override
  State<PantallaInsumos> createState() => _PantallaInsumosState();
}

class _PantallaInsumosState extends State<PantallaInsumos> {
  final _vista = GlobalKey<VistaAsyncState<List<Map<String, dynamic>>>>();

  @override
  Widget build(BuildContext context) {
    final gestiona = usuarioDe(context).puede('insumos.gestionar');
    return Scaffold(
      appBar: AppBar(title: const Text('Insumos')),
      floatingActionButton: gestiona
          ? FloatingActionButton.extended(
              onPressed: () async {
                final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const IngresoInsumos()));
                if (ok == true) _vista.currentState?.recargar();
              },
              icon: const Icon(Icons.add),
              label: const Text('Registrar ingreso'),
            )
          : null,
      body: VistaAsync<List<Map<String, dynamic>>>(
        key: _vista,
        cargar: () async => ((await apiDe(context).get('/insumos', {'activo': true})) as List).cast<Map<String, dynamic>>(),
        builder: (context, lista, _) => lista.isEmpty
            ? const Mensaje(icono: Icons.category_outlined, texto: 'No hay insumos activos.')
            : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 88), children: [
                for (final i in lista)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Bloque(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${i['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            if (i['esGranel'] == true)
                              const Text('Aceite a granel (en turriles)', style: TextStyle(color: Marca.tintaSuave, fontSize: 12.5))
                            else if (_presentaciones(i).isNotEmpty)
                              Text(
                                _presentaciones(i).map((p) => '${p['nombre']} × ${_num(p['unidadesPorEmpaque'])}').join(' · '),
                                style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
                              ),
                          ]),
                        ),
                        const SizedBox(width: 8),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text('${_num(i['stock'])} ${_unidad(i['unidad'])}',
                              style: TextStyle(fontWeight: FontWeight.w800, color: i['stockBajo'] == true ? Marca.tomate : Marca.verde)),
                          if (i['stockBajo'] == true) const Etiqueta('Stock bajo', color: Marca.tomate),
                        ]),
                      ]),
                    ),
                  ),
              ]),
      ),
    );
  }
}

// ─── Ingreso múltiple ───

class _ItemIngreso {
  _ItemIngreso(this.insumo);

  final Map<String, dynamic> insumo;
  final empaques = <String, int>{};
  final sueltas = TextEditingController();

  double get cantidadSuelta => double.tryParse(sueltas.text.replaceAll(',', '.')) ?? 0;

  double get total =>
      cantidadSuelta +
      _presentaciones(insumo).fold<double>(0, (a, p) => a + (empaques[p['id']] ?? 0) * aNum(p['unidadesPorEmpaque']));
}

class IngresoInsumos extends StatefulWidget {
  const IngresoInsumos({super.key});

  @override
  State<IngresoInsumos> createState() => _IngresoInsumosState();
}

class _IngresoInsumosState extends State<IngresoInsumos> {
  final _items = <_ItemIngreso>[];
  final _obs = TextEditingController();

  @override
  void dispose() {
    _obs.dispose();
    for (final i in _items) {
      i.sueltas.dispose();
    }
    super.dispose();
  }

  Future<void> _agregar(List<Map<String, dynamic>> insumos) async {
    final usados = _items.map((i) => i.insumo['id']).toSet();
    final libres = insumos.where((i) => i['esGranel'] != true && !usados.contains(i['id'])).toList();
    if (libres.isEmpty) return avisar(context, 'Ya agregó todos los insumos');
    final i = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (c, scroll) => ListView(controller: scroll, children: [
          for (final i in libres)
            ListTile(
              title: Text('${i['nombre']}'),
              subtitle: Text('Stock: ${_num(i['stock'])} ${_unidad(i['unidad'])}'),
              onTap: () => Navigator.pop(c, i),
            ),
        ]),
      ),
    );
    if (i != null) setState(() => _items.add(_ItemIngreso(i)));
  }

  Future<void> _guardar() async {
    final items = [
      for (final i in _items)
        if (i.total > 0)
          {
            'insumoId': i.insumo['id'],
            'empaques': [
              for (final e in i.empaques.entries)
                if (e.value > 0) {'presentacionId': e.key, 'cantidad': e.value},
            ],
            'cantidad': i.cantidadSuelta,
          },
    ];
    if (items.isEmpty) return avisar(context, 'Indique cuánto ingresó', error: true);
    final ok = await ejecutar(
      context,
      () => apiDe(context).post('/insumos/ingresos', {
        'items': items,
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
      }),
      exito: 'Ingreso registrado',
    );
    if (ok != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final conCantidad = _items.where((i) => i.total > 0).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Ingreso de insumos')),
      body: VistaAsync<List<Map<String, dynamic>>>(
        cargar: () async => ((await apiDe(context).get('/insumos', {'activo': true})) as List).cast<Map<String, dynamic>>(),
        builder: (context, insumos, _) => ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
          for (final i in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Bloque(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${i.insumo['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    IconButton(
                      tooltip: 'Quitar',
                      onPressed: () => setState(() => _items.remove(i)),
                      icon: const Icon(Icons.delete_outline, color: Marca.tomate),
                    ),
                  ]),
                  for (final p in _presentaciones(i.insumo))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${p['nombre']} × ${_num(p['unidadesPorEmpaque'])}'),
                            if ('${p['proveedor'] ?? ''}'.isNotEmpty)
                              Text('${p['proveedor']}', style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
                          ]),
                        ),
                        Contador(
                          valor: i.empaques[p['id']] ?? 0,
                          onChanged: (v) => setState(() => i.empaques[p['id'] as String] = v),
                        ),
                      ]),
                    ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextField(
                      controller: i.sueltas,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: InputDecoration(
                        labelText: _presentaciones(i.insumo).isEmpty ? 'Cantidad' : 'Sueltas (fuera de empaque)',
                        suffixText: _unidad(i.insumo['unidad']),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('Total: ${_num(i.total)} ${_unidad(i.insumo['unidad'])}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          if (_items.length < 50)
            OutlinedButton.icon(
              onPressed: () => _agregar(insumos),
              icon: const Icon(Icons.add),
              label: const Text('Agregar insumo'),
            ),
          const SizedBox(height: 12),
          TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
        ]),
      ),
      bottomNavigationBar: BarraAccion(
        texto: conCantidad == 0 ? 'Registrar ingreso' : 'Registrar $conCantidad insumo${conCantidad == 1 ? '' : 's'}',
        icono: Icons.check,
        onPressed: conCantidad == 0 ? null : _guardar,
      ),
    );
  }
}
