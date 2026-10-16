import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

// ─── Lista de producciones ───

class PantallaProduccion extends StatefulWidget {
  const PantallaProduccion({super.key});

  @override
  State<PantallaProduccion> createState() => _PantallaProduccionState();
}

class _PantallaProduccionState extends State<PantallaProduccion> {
  final _vista = GlobalKey<VistaAsyncState<List<Map<String, dynamic>>>>();

  @override
  Widget build(BuildContext context) {
    final puedeCrear = usuarioDe(context).puede('produccion.crear');
    return Scaffold(
      appBar: AppBar(title: const Text('Producción')),
      floatingActionButton: puedeCrear
          ? FloatingActionButton.extended(
              onPressed: () async {
                final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const NuevaProduccion()));
                if (ok == true) _vista.currentState?.recargar();
              },
              icon: const Icon(Icons.add),
              label: const Text('Nueva producción'),
            )
          : null,
      body: VistaAsync<List<Map<String, dynamic>>>(
        key: _vista,
        cargar: () async {
          final r = await apiDe(context).get('/producciones', {'porPagina': 50}) as Map<String, dynamic>;
          return (r['datos'] as List).cast<Map<String, dynamic>>();
        },
        builder: (context, lista, _) => lista.isEmpty
            ? const Mensaje(icono: Icons.precision_manufacturing_outlined, texto: 'Aún no hay producciones.')
            : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 88), children: [
                for (final p in lista)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Bloque(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Text('${p['producto']?['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          ),
                          if (p['estado'] == 'ANULADA') const Etiqueta('Anulada', color: Marca.tomate),
                        ]),
                        Text(
                          '${dia(p['fecha'])} · ${p['responsable']?['nombre'] ?? ''}${p['lote'] != null ? ' · ${p['lote']['codigo']}' : ''}',
                          style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
                        ),
                        const SizedBox(height: 6),
                        Wrap(spacing: 14, children: [
                          if (aInt(p['unidades']) > 0) Text('${p['unidades']} llenadas'),
                          if (aInt(p['etiquetadas']) > 0) Text('${p['etiquetadas']} etiquetadas'),
                          if (aInt(p['paquetes']) > 0) Text('${p['paquetes']} paq.', style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (aNum(p['litrosEnvasados']) > 0) Text(litros(p['litrosEnvasados'])),
                        ]),
                      ]),
                    ),
                  ),
              ]),
      ),
    );
  }
}

// ─── Nueva producción ───

class _Linea {
  _Linea(this.producto);

  final Map<String, dynamic> producto;
  int unidades = 0;
  int etiquetadas = 0;
  int paquetes = 0;

  bool get vacia => unidades + etiquetadas + paquetes == 0;
  Map<String, dynamic> get cuerpo =>
      {'productoId': producto['id'], 'unidades': unidades, 'etiquetadas': etiquetadas, 'paquetes': paquetes};
}

class _Turril {
  _Turril(this.datos, double litros) : litros = TextEditingController(text: _num(litros));

  final Map<String, dynamic> datos;
  final TextEditingController litros;

  double get valor => double.tryParse(litros.text.replaceAll(',', '.')) ?? 0;
}

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

class NuevaProduccion extends StatefulWidget {
  const NuevaProduccion({super.key});

  @override
  State<NuevaProduccion> createState() => _NuevaProduccionState();
}

class _NuevaProduccionState extends State<NuevaProduccion> {
  final _lineas = <_Linea>[];
  final _obs = TextEditingController();
  Map<String, dynamic>? _previa;
  List<_Turril> _turriles = [];
  bool _calculando = false;

  @override
  void dispose() {
    _obs.dispose();
    for (final t in _turriles) {
      t.litros.dispose();
    }
    super.dispose();
  }

  void _cambio(VoidCallback f) => setState(() {
        f();
        _previa = null;
      });

  Future<void> _agregar(List<Map<String, dynamic>> productos) async {
    final usados = _lineas.map((l) => l.producto['id']).toSet();
    final libres = productos.where((p) => !usados.contains(p['id'])).toList();
    if (libres.isEmpty) return avisar(context, 'Ya agregó todos los productos');
    final p = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      builder: (c) => ListView(shrinkWrap: true, children: [
        for (final p in libres)
          ListTile(
            title: Text('${p['nombre']}'),
            subtitle: Text('${p['unidadesPorPaquete']} u. por paquete'),
            onTap: () => Navigator.pop(c, p),
          ),
      ]),
    );
    if (p != null) _cambio(() => _lineas.add(_Linea(p)));
  }

  Future<void> _calcular() async {
    if (_lineas.isEmpty || _lineas.any((l) => l.vacia)) {
      return avisar(context, 'Cada producto debe llenar, etiquetar o empaquetar algo', error: true);
    }
    setState(() => _calculando = true);
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/producciones/vista-previa', {'lineas': [for (final l in _lineas) l.cuerpo]}),
    );
    if (!mounted) return;
    setState(() {
      _calculando = false;
      if (r == null) return;
      _previa = (r as Map).cast<String, dynamic>();
      for (final t in _turriles) {
        t.litros.dispose();
      }
      _turriles = [
        for (final t in (_previa!['turrilesSugeridos'] as List).cast<Map<String, dynamic>>()) _Turril(t, aNum(t['litros'])),
      ];
    });
  }

  Future<void> _registrar() async {
    final turriles = [
      for (final t in _turriles)
        if (t.valor > 0) {'depositoId': t.datos['depositoId'], 'litros': t.valor},
    ];
    final ok = await ejecutar(
      context,
      () => apiDe(context).post('/producciones', {
        'lineas': [for (final l in _lineas) l.cuerpo],
        'turriles': turriles,
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
      }),
      exito: 'Producción registrada',
    );
    if (ok != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final previa = _previa;
    final errores = previa == null
        ? const <String>[]
        : [
            for (final l in (previa['lineas'] as List).cast<Map<String, dynamic>>())
              if (l['error'] != null) '${l['producto']?['nombre']}: ${l['error']}',
          ];
    final listo = previa != null && errores.isEmpty && previa['alcanzaInsumos'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva producción')),
      body: VistaAsync<List<Map<String, dynamic>>>(
        cargar: () async => ((await apiDe(context).get('/productos', {'activo': true})) as List).cast<Map<String, dynamic>>(),
        builder: (context, productos, _) => ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
          const Text(
            'Llenadas: botellas con aceite (crean un lote). Etiquetadas y paquetes salen de las botellas en proceso.',
            style: TextStyle(color: Marca.tintaSuave, fontSize: 13),
          ),
          const SizedBox(height: 8),
          for (final l in _lineas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Bloque(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${l.producto['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    IconButton(
                      tooltip: 'Quitar',
                      onPressed: () => _cambio(() => _lineas.remove(l)),
                      icon: const Icon(Icons.delete_outline, color: Marca.tomate),
                    ),
                  ]),
                  _FilaCantidad('Llenadas (u.)', l.unidades, (v) => _cambio(() => l.unidades = v)),
                  _FilaCantidad('Etiquetadas (u.)', l.etiquetadas, (v) => _cambio(() => l.etiquetadas = v)),
                  _FilaCantidad('Paquetes', l.paquetes, (v) => _cambio(() => l.paquetes = v)),
                ]),
              ),
            ),
          if (_lineas.length < 10)
            OutlinedButton.icon(
              onPressed: () => _agregar(productos),
              icon: const Icon(Icons.add),
              label: const Text('Agregar producto'),
            ),
          if (previa != null) ..._resultado(previa, errores),
          const SizedBox(height: 12),
          TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
        ]),
      ),
      bottomNavigationBar: previa == null
          ? BarraAccion(
              texto: _calculando ? 'Calculando…' : 'Calcular',
              icono: Icons.calculate_outlined,
              onPressed: _lineas.isEmpty || _calculando ? null : _calcular,
            )
          : BarraAccion(texto: 'Registrar producción', icono: Icons.check, onPressed: listo ? _registrar : null),
    );
  }

  List<Widget> _resultado(Map<String, dynamic> p, List<String> errores) {
    final necesarios = aNum(p['litrosNecesarios']);
    final insumos = (p['insumos'] as List).cast<Map<String, dynamic>>();
    final usados = _turriles.fold<double>(0, (a, t) => a + t.valor);
    return [
      for (final e in errores)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(e, style: const TextStyle(color: Marca.tomate, fontWeight: FontWeight.w600)),
        ),
      if (necesarios > 0) ...[
        const Titulo('Aceite'),
        Bloque(
          child: Column(children: [
            Dato('Necesario', '${litros(necesarios)} · ${p['vistaNecesaria']?['texto'] ?? ''}', fuerte: true),
            Dato('Disponible en turriles', litros(p['litrosDisponibles']),
                color: p['alcanzaGranel'] == true ? null : Marca.tomate),
            Dato('Sacado de turriles', litros(usados), color: usados + 0.001 < necesarios ? Marca.tomate : null),
            if (_turriles.isNotEmpty) const Divider(height: 20),
            for (final t in _turriles)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Turril ${t.datos['numero']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('Saldo ${litros(t.datos['saldoLitros'])} · vence ${dia(t.datos['fechaVencimiento'])}',
                          style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
                    ]),
                  ),
                  SizedBox(
                    width: 100,
                    child: TextField(
                      controller: t.litros,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(suffixText: 'L', isDense: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ]),
              ),
            if (_turriles.isNotEmpty)
              const Text('Ajuste los litros si sacó más o menos de cada turril; la diferencia queda como merma.',
                  style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave)),
          ]),
        ),
      ],
      if (insumos.isNotEmpty) ...[
        const Titulo('Insumos'),
        Bloque(
          child: Column(children: [
            for (final i in insumos)
              Dato(
                '${i['nombre']}',
                '${_num(aNum(i['cantidad']))} de ${_num(aNum(i['disponible']))} ${i['unidad']}',
                color: i['alcanza'] == true ? null : Marca.tomate,
              ),
          ]),
        ),
        if (p['alcanzaInsumos'] != true)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('No alcanzan los insumos marcados en rojo.', style: TextStyle(color: Marca.tomate)),
          ),
      ],
    ];
  }
}

class _FilaCantidad extends StatelessWidget {
  const _FilaCantidad(this.etiqueta, this.valor, this.onChanged);

  final String etiqueta;
  final int valor;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Expanded(child: Text(etiqueta)),
          Contador(valor: valor, onChanged: onChanged),
        ]),
      );
}

// ─── Botellas en proceso ───

class PantallaProceso extends StatelessWidget {
  const PantallaProceso({super.key});

  @override
  Widget build(BuildContext context) {
    final puedeBaja = usuarioDe(context).puede('produccion.crear');
    return Scaffold(
      appBar: AppBar(title: const Text('Botellas en proceso')),
      body: VistaAsync<List<Map<String, dynamic>>>(
        cargar: () async => ((await apiDe(context).get('/proceso')) as List).cast<Map<String, dynamic>>(),
        builder: (context, lista, recargar) {
          final conSaldo = lista.where((p) => aInt(p['sinEtiqueta']) + aInt(p['etiquetadas']) > 0).toList();
          if (conSaldo.isEmpty) return const Mensaje(icono: Icons.liquor_outlined, texto: 'No hay botellas en proceso.');
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final p in conSaldo) ...[
              Titulo('${p['nombre']}'),
              for (final l in (p['lotes'] as List).cast<Map<String, dynamic>>())
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Bloque(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${l['codigo']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${l['sinEtiqueta']} sin etiqueta · ${l['etiquetadas']} etiquetadas',
                              style: const TextStyle(color: Marca.tintaSuave, fontSize: 13)),
                        ]),
                      ),
                      if (puedeBaja)
                        TextButton(
                          onPressed: () async {
                            if (await _baja(context, l)) recargar();
                          },
                          child: const Text('Dar de baja'),
                        ),
                    ]),
                  ),
                ),
            ],
          ]);
        },
      ),
    );
  }

  Future<bool> _baja(BuildContext context, Map<String, dynamic> lote) async {
    var estado = aInt(lote['sinEtiqueta']) > 0 ? 'SIN_ETIQUETA' : 'ETIQUETADA';
    var unidades = 0;
    final motivo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final max = aInt(estado == 'SIN_ETIQUETA' ? lote['sinEtiqueta'] : lote['etiquetadas']);
        return AlertDialog(
          title: Text('Baja · ${lote['codigo']}'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'SIN_ETIQUETA', label: Text('Sin etiqueta')),
                ButtonSegment(value: 'ETIQUETADA', label: Text('Etiquetadas')),
              ],
              selected: {estado},
              onSelectionChanged: (s) => set(() {
                estado = s.first;
                unidades = 0;
              }),
            ),
            const SizedBox(height: 12),
            Center(child: Contador(valor: unidades, max: max, onChanged: (v) => set(() => unidades = v))),
            const SizedBox(height: 12),
            TextField(controller: motivo, decoration: const InputDecoration(labelText: 'Motivo * (rota, derramada…)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: unidades == 0 ? null : () => Navigator.pop(c, true), child: const Text('Dar de baja')),
          ],
        );
      }),
    );
    if (ok != true || !context.mounted) return false;
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/proceso/bajas', {
        'loteId': lote['loteId'],
        'estado': estado,
        'unidades': unidades,
        'motivo': motivo.text.trim(),
      }),
      exito: 'Baja registrada',
    );
    return r != null;
  }
}
