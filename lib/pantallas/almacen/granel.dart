import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

const _estados = {'LLENO': 'Lleno', 'EN_USO': 'En uso', 'VACIO': 'Vacío', 'INACTIVO': 'Inactivo'};
const _tipoPrestamo = {'PRESTAMO': 'Nos prestó', 'DEVOLUCION': 'Le devolvimos', 'AJUSTE': 'Ajuste'};

final _soloDigitos = [FilteringTextInputFormatter.digitsOnly];

/// Turriles que le debemos a un proveedor (sin distinguir mayúsculas ni espacios).
int _debemosA(Map<String, dynamic>? prestamos, String proveedor) {
  final clave = proveedor.trim().toLowerCase();
  if (clave.isEmpty || prestamos == null) return 0;
  for (final p in (prestamos['proveedores'] as List? ?? const [])) {
    if ('${p['proveedor']}'.trim().toLowerCase() == clave) return aInt(p['debemos']);
  }
  return 0;
}

// ─── Turriles y tanques ───

class PantallaGranel extends StatefulWidget {
  const PantallaGranel({super.key});

  @override
  State<PantallaGranel> createState() => _PantallaGranelState();
}

class _PantallaGranelState extends State<PantallaGranel> {
  final _vista = GlobalKey<VistaAsyncState<(Map<String, dynamic>, List<Map<String, dynamic>>, Map<String, dynamic>)>>();
  String _filtro = 'DISPONIBLES';

  Future<void> _abrir(Widget pantalla) async {
    final cambio = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => pantalla));
    if (cambio == true) _vista.currentState?.recargar();
  }

  @override
  Widget build(BuildContext context) {
    final gestiona = usuarioDe(context).puede('granel.gestionar');
    const filtros = {'DISPONIBLES': 'Con aceite', 'VACIO': 'Vacíos', '': 'Todos'};
    return Scaffold(
      appBar: AppBar(title: const Text('Aceite a granel'), actions: [
        IconButton(
          tooltip: 'Turriles prestados',
          onPressed: () => _abrir(const PantallaPrestados()),
          icon: const Icon(Icons.handshake_outlined),
        ),
        IconButton(
          tooltip: 'Recepciones',
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _Recepciones())),
          icon: const Icon(Icons.history),
        ),
      ]),
      floatingActionButton: gestiona
          ? FloatingActionButton.extended(
              onPressed: () => _abrir(const NuevaRecepcion()),
              icon: const Icon(Icons.add),
              label: const Text('Recibir turriles'),
            )
          : null,
      body: VistaAsync<(Map<String, dynamic>, List<Map<String, dynamic>>, Map<String, dynamic>)>(
        key: _vista,
        cargar: () async {
          final api = apiDe(context);
          final r = await Future.wait([api.get('/granel/resumen'), api.get('/granel', {'estado': _filtro}), api.get('/granel/prestamos')]);
          return (
            (r[0] as Map).cast<String, dynamic>(),
            (r[1] as List).cast<Map<String, dynamic>>(),
            (r[2] as Map).cast<String, dynamic>(),
          );
        },
        builder: (context, datos, recargar) {
          final (resumen, depositos, prestamos) = datos;
          final debemos = aInt(prestamos['totalDebemos']);
          return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 88), children: [
            Bloque(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(litros(resumen['totalLitros']), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Marca.verde)),
                Text('${resumen['vista']?['texto'] ?? ''}', style: const TextStyle(color: Marca.tintaSuave)),
                const SizedBox(height: 8),
                Dato('Llenos / en uso', '${resumen['llenos']} / ${resumen['enUso']}'),
                if (aInt(resumen['vencidos']?['cantidad']) > 0)
                  Dato('Vencidos', '${resumen['vencidos']['cantidad']} · ${litros(resumen['vencidos']['litros'])}', color: Marca.tomate),
                if (aInt(resumen['porVencer']?['cantidad']) > 0)
                  Dato('Por vencer', '${resumen['porVencer']['cantidad']} · ${litros(resumen['porVencer']['litros'])}'),
              ]),
            ),
            const SizedBox(height: 8),
            Bloque(
              onTap: () => _abrir(const PantallaPrestados()),
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
              child: Row(children: [
                const Icon(Icons.handshake_outlined, color: Marca.verdeVivo),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    debemos == 0 ? 'No le debemos turriles a ningún proveedor' : 'Le debemos $debemos turril${debemos == 1 ? '' : 'es'} a proveedores',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.chevron_right, color: Marca.tintaSuave),
              ]),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 6, children: [
              for (final f in filtros.entries)
                ChoiceChip(
                  label: Text(f.value),
                  selected: _filtro == f.key,
                  onSelected: (_) {
                    setState(() => _filtro = f.key);
                    recargar();
                  },
                ),
            ]),
            const SizedBox(height: 8),
            if (depositos.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Center(child: Text('No hay turriles en este filtro.', style: TextStyle(color: Marca.tintaSuave))),
              ),
            for (final d in depositos)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _TarjetaDeposito(
                  d: d,
                  onTap: gestiona && d['estado'] != 'INACTIVO'
                      ? () async {
                          if (await _medir(context, d)) recargar();
                        }
                      : null,
                ),
              ),
          ]);
        },
      ),
    );
  }

  /// Ajuste por medición: se indica cuánto aceite queda realmente en el turril.
  Future<bool> _medir(BuildContext context, Map<String, dynamic> d) async {
    final saldo = TextEditingController(text: _num(aNum(d['saldoLitros'])));
    final motivo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Medir ${_nombre(d)}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Saldo en el sistema: ${litros(d['saldoLitros'])}', style: const TextStyle(color: Marca.tintaSuave)),
          const SizedBox(height: 12),
          TextField(
            controller: saldo,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: const InputDecoration(labelText: 'Litros medidos', suffixText: 'L'),
          ),
          const SizedBox(height: 12),
          TextField(controller: motivo, decoration: const InputDecoration(labelText: 'Motivo *')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ajustar')),
        ],
      ),
    );
    final valor = double.tryParse(saldo.text.replaceAll(',', '.'));
    if (ok != true || !context.mounted) return false;
    if (valor == null || valor < 0) {
      avisar(context, 'Indique los litros medidos', error: true);
      return false;
    }
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/granel/${d['id']}/ajuste', {'saldoRealLitros': valor, 'motivo': motivo.text.trim()}),
      exito: 'Saldo ajustado',
    );
    return r != null;
  }
}

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
String _nombre(Map<String, dynamic> d) => '${d['tipo'] == 'TANQUE' ? 'Tanque' : 'Turril'} ${d['numero']}';

class _TarjetaDeposito extends StatelessWidget {
  const _TarjetaDeposito({required this.d, this.onTap});

  final Map<String, dynamic> d;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final capacidad = aNum(d['capacidadLitros']);
    final saldo = aNum(d['saldoLitros']);
    return Bloque(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_nombre(d), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text(
                [d['insumo']?['nombre'], if ('${d['proveedor'] ?? ''}'.isNotEmpty) d['proveedor'], 'vence ${dia(d['fechaVencimiento'])}'].join(' · '),
                style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
              ),
            ]),
          ),
          Text(litros(saldo), style: const TextStyle(fontWeight: FontWeight.w800, color: Marca.verde)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: capacidad > 0 ? (saldo / capacidad).clamp(0, 1) : 0,
            minHeight: 6,
            backgroundColor: Marca.verde.withValues(alpha: 0.08),
            color: d['vencido'] == true ? Marca.tomate : Marca.oro,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Etiqueta(_estados[d['estado']] ?? '${d['estado']}', color: Etiqueta.deEstado('${d['estado']}')),
          if (d['vencido'] == true) const Etiqueta('Vencido', color: Marca.tomate),
          if (d['porVencer'] == true) Etiqueta('Vence en ${d['diasParaVencer']} días', color: Etiqueta.deEstado('PENDIENTE')),
        ]),
      ]),
    );
  }
}

// ─── Recepción de turriles ───

class _FilaTurril {
  _FilaTurril({this.vence, String litros = ''}) : litros = TextEditingController(text: litros);

  final numero = TextEditingController();
  final TextEditingController litros;
  DateTime? vence;

  void dispose() {
    numero.dispose();
    litros.dispose();
  }
}

class NuevaRecepcion extends StatefulWidget {
  const NuevaRecepcion({super.key});

  @override
  State<NuevaRecepcion> createState() => _NuevaRecepcionState();
}

class _NuevaRecepcionState extends State<NuevaRecepcion> {
  final _proveedor = TextEditingController();
  final _obs = TextEditingController();
  final _propios = TextEditingController();
  final _devueltos = TextEditingController();
  final _filas = [_FilaTurril()];
  DateTime _fecha = DateTime.now();
  bool _guardando = false;
  Map<String, dynamic>? _prestamos;

  @override
  void initState() {
    super.initState();
    // Cuánto le debemos a cada proveedor, para mostrar cómo queda la cuenta
    apiDe(context).get('/granel/prestamos').then((r) {
      if (mounted) setState(() => _prestamos = (r as Map).cast<String, dynamic>());
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [_proveedor, _obs, _propios, _devueltos]) {
      c.dispose();
    }
    for (final f in _filas) {
      f.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _elegirDia(DateTime? inicial, {bool futuro = true}) => showDatePicker(
        context: context,
        initialDate: inicial ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: futuro ? DateTime(DateTime.now().year + 10) : DateTime.now(),
      );

  int? get _nPropios => int.tryParse(_propios.text);
  int get _nDevueltos => int.tryParse(_devueltos.text) ?? 0;
  int get _debemosAntes => _debemosA(_prestamos, _proveedor.text);

  Future<void> _guardar() async {
    for (final (i, f) in _filas.indexed) {
      if (f.numero.text.trim().isEmpty || f.vence == null) {
        return avisar(context, 'Turril ${i + 1}: falta el número o la fecha de vencimiento', error: true);
      }
    }
    final propios = _nPropios;
    if (_proveedor.text.trim().isEmpty) return avisar(context, 'Indique el proveedor', error: true);
    if (propios == null) return avisar(context, 'Indique cuántos de estos turriles son nuestros', error: true);
    if (propios > _filas.length) {
      return avisar(context, 'Los turriles nuestros no pueden ser más que los recibidos (${_filas.length})', error: true);
    }
    final puedeLlevar = _debemosAntes + _filas.length - propios;
    if (_nDevueltos > puedeLlevar) {
      return avisar(context, 'Solo le deberíamos $puedeLlevar turriles; no puede llevarse $_nDevueltos', error: true);
    }
    final turriles = [
      for (final f in _filas)
        {
          'numero': f.numero.text.trim(),
          'fechaVencimiento': diaApi(f.vence!),
          if ((double.tryParse(f.litros.text.replaceAll(',', '.')) ?? 0) > 0) 'litros': double.parse(f.litros.text.replaceAll(',', '.')),
        },
    ];
    setState(() => _guardando = true);
    final ok = await ejecutar(
      context,
      () => apiDe(context).post('/granel/recepciones', {
        'proveedor': _proveedor.text.trim(),
        'fechaRecepcion': diaApi(_fecha),
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
        'propios': propios,
        if (_nDevueltos > 0) 'devueltos': _nDevueltos,
        'turriles': turriles,
      }),
      exito: '${turriles.length} turriles recibidos',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok != null) Navigator.pop(context, true);
  }

  Widget _cuenta() {
    final propios = _nPropios;
    if (_proveedor.text.trim().isEmpty || propios == null || propios > _filas.length) return const SizedBox.shrink();
    final prestados = _filas.length - propios;
    final despues = _debemosAntes + prestados - _nDevueltos;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        'Nos presta $prestados · le debíamos $_debemosAntes · le deberemos ${despues < 0 ? 0 : despues} turriles',
        style: TextStyle(fontWeight: FontWeight.w600, color: despues < 0 ? Marca.tomate : Marca.verdeVivo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final conocidos = [
      for (final p in (_prestamos?['proveedores'] as List? ?? const [])) '${p['proveedor']}',
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Recibir turriles')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
        TextField(
          controller: _proveedor,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Proveedor *'),
        ),
        if (conocidos.isNotEmpty && _proveedor.text.trim().isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              for (final p in conocidos)
                ActionChip(label: Text(p), onPressed: () => setState(() => _proveedor.text = p)),
            ]),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final d = await _elegirDia(_fecha, futuro: false);
            if (d != null) setState(() => _fecha = d);
          },
          icon: const Icon(Icons.event),
          label: Text('Recibido el ${dia(diaApi(_fecha))}'),
        ),
        Titulo('Turriles (${_filas.length})'),
        for (final (i, f) in _filas.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Bloque(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: f.numero,
                      decoration: InputDecoration(labelText: 'Número del turril ${i + 1} *', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: f.litros,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(labelText: 'Litros', hintText: 'lleno', suffixText: 'L', isDense: true),
                    ),
                  ),
                  if (_filas.length > 1)
                    IconButton(
                      tooltip: 'Quitar',
                      onPressed: () => setState(() => _filas.removeAt(i).dispose()),
                      icon: const Icon(Icons.close),
                    ),
                ]),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await _elegirDia(f.vence);
                    if (d != null) setState(() => f.vence = d);
                  },
                  icon: const Icon(Icons.event_busy_outlined, size: 18),
                  label: Text(f.vence == null ? 'Vencimiento *' : 'Vence ${dia(diaApi(f.vence!))}'),
                ),
              ]),
            ),
          ),
        if (_filas.length < 200)
          OutlinedButton.icon(
            onPressed: () => setState(() => _filas.add(_FilaTurril(vence: _filas.last.vence, litros: _filas.last.litros.text))),
            icon: const Icon(Icons.add),
            label: const Text('Agregar turril'),
          ),
        const Text('Si deja los litros vacíos se toma el turril lleno.', style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave)),
        Titulo('Turriles nuestros y prestados'),
        Bloque(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _propios,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              inputFormatters: _soloDigitos,
              decoration: const InputDecoration(
                labelText: 'De estos, ¿cuántos son nuestros? *',
                helperText: 'Los demás nos los presta el proveedor',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _devueltos,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              inputFormatters: _soloDigitos,
              decoration: const InputDecoration(
                labelText: 'Vacíos prestados que se llevó',
                hintText: '0',
                helperText: 'Turriles suyos que le devolvimos en esta entrega',
              ),
            ),
            _cuenta(),
          ]),
        ),
        const SizedBox(height: 12),
        TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
      ]),
      bottomNavigationBar: BarraAccion(
        texto: _guardando ? 'Guardando…' : 'Registrar ${_filas.length} turril${_filas.length == 1 ? '' : 'es'}',
        icono: Icons.check,
        onPressed: _guardando ? null : _guardar,
      ),
    );
  }
}

class _Recepciones extends StatelessWidget {
  const _Recepciones();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recepciones')),
      body: VistaAsync<List<Map<String, dynamic>>>(
        cargar: () async => ((await apiDe(context).get('/granel/recepciones')) as List).cast<Map<String, dynamic>>(),
        builder: (context, lista, _) => lista.isEmpty
            ? const Mensaje(icono: Icons.history, texto: 'Aún no hay recepciones.')
            : ListView(padding: const EdgeInsets.all(12), children: [
                for (final r in lista)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Bloque(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${'${r['proveedor'] ?? ''}'.isEmpty ? 'Sin proveedor' : r['proveedor']}',
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('${dia(r['fecha'])}${r['recibidoPor'] != null ? ' · ${r['recibidoPor']}' : ''}',
                                  style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text('${r['turriles']} turriles', style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('${r['vista']?['texto'] ?? ''}', style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
                          ]),
                        ]),
                        if (_detallePrestamo(r) case final texto?)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(texto, style: const TextStyle(color: Marca.verdeVivo, fontSize: 12.5, fontWeight: FontWeight.w600)),
                          ),
                      ]),
                    ),
                  ),
              ]),
      ),
    );
  }

  /// "Nuestros 4 · prestados 12 · devolvimos 3 vacíos", o null si no se indicó.
  static String? _detallePrestamo(Map<String, dynamic> r) {
    final prestados = r['prestados'];
    final devueltos = aInt(r['devueltos']);
    if (prestados == null && devueltos == 0) return null;
    return [
      if (prestados != null) 'Nuestros ${aInt(r['turriles']) - aInt(prestados)} · prestados ${aInt(prestados)}',
      if (devueltos > 0) 'devolvimos $devueltos vacíos',
    ].join(' · ');
  }
}

// ─── Turriles prestados por el proveedor ───

class PantallaPrestados extends StatefulWidget {
  const PantallaPrestados({super.key});

  @override
  State<PantallaPrestados> createState() => _PantallaPrestadosState();
}

class _PantallaPrestadosState extends State<PantallaPrestados> {
  final _vista = GlobalKey<VistaAsyncState<Map<String, dynamic>>>();
  bool _cambio = false;

  /// Devolución de vacíos fuera de una entrega de aceite.
  Future<void> _devolver(Map<String, dynamic> p) async {
    final debemos = aInt(p['debemos']);
    final cantidad = TextEditingController();
    final obs = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Devolver vacíos a ${p['proveedor']}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Le debemos $debemos turril${debemos == 1 ? '' : 'es'}.', style: const TextStyle(color: Marca.tintaSuave)),
          const SizedBox(height: 12),
          TextField(
            controller: cantidad,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: _soloDigitos,
            decoration: const InputDecoration(labelText: 'Turriles vacíos que se lleva *'),
          ),
          const SizedBox(height: 12),
          TextField(controller: obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Registrar')),
        ],
      ),
    );
    final n = int.tryParse(cantidad.text) ?? 0;
    if (ok != true || !mounted) return;
    if (n < 1 || n > debemos) {
      return avisar(context, n < 1 ? 'Indique cuántos turriles se lleva' : 'Solo le debemos $debemos turriles', error: true);
    }
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/granel/prestamos', {
        'tipo': 'DEVOLUCION',
        'proveedor': p['proveedor'],
        'cantidad': n,
        if (obs.text.trim().isNotEmpty) 'observacion': obs.text.trim(),
      }),
      exito: 'Devolución registrada',
    );
    if (r != null) {
      _cambio = true;
      _vista.currentState?.recargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final gestiona = usuarioDe(context).puede('granel.gestionar');
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho) Navigator.pop(context, _cambio);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Turriles prestados')),
        body: VistaAsync<Map<String, dynamic>>(
          key: _vista,
          cargar: () async => ((await apiDe(context).get('/granel/prestamos')) as Map).cast<String, dynamic>(),
          builder: (context, datos, _) {
            final proveedores = (datos['proveedores'] as List).cast<Map<String, dynamic>>();
            final movimientos = (datos['movimientos'] as List).cast<Map<String, dynamic>>();
            if (proveedores.isEmpty) {
              return const Mensaje(
                icono: Icons.handshake_outlined,
                texto: 'Aún no hay turriles prestados.\nSe registran al recibir turriles indicando cuántos son nuestros.',
              );
            }
            return ListView(padding: const EdgeInsets.all(12), children: [
              Bloque(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${aInt(datos['totalDebemos'])}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Marca.verde)),
                  const Text('turriles que le debemos a proveedores', style: TextStyle(color: Marca.tintaSuave)),
                ]),
              ),
              const Titulo('Por proveedor'),
              for (final p in proveedores)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Bloque(
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${p['proveedor']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            aInt(p['debemos']) == 0 ? 'Cuenta al día' : 'Le debemos ${p['debemos']}',
                            style: TextStyle(color: aInt(p['debemos']) == 0 ? Marca.tintaSuave : Marca.verdeVivo, fontWeight: FontWeight.w600),
                          ),
                        ]),
                      ),
                      if (gestiona && aInt(p['debemos']) > 0)
                        OutlinedButton(onPressed: () => _devolver(p), child: const Text('Devolver vacíos')),
                    ]),
                  ),
                ),
              const Titulo('Últimos movimientos'),
              for (final m in movimientos.take(30))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Bloque(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${_tipoPrestamo[m['tipo']] ?? m['tipo']} · ${m['proveedor']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                            [fechaHora(m['fecha']), m['usuario']?['nombre'], if ('${m['observacion'] ?? ''}'.isNotEmpty) m['observacion']].join(' · '),
                            style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
                          ),
                        ]),
                      ),
                      Text(
                        '${aInt(m['cantidad']) > 0 ? '+' : ''}${m['cantidad']}',
                        style: TextStyle(fontWeight: FontWeight.w800, color: aInt(m['cantidad']) > 0 ? Marca.ambar : Marca.verdeVivo),
                      ),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }
}
