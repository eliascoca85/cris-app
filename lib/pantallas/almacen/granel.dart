import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

// Igual que la web (panel/granel): turriles y tanques, recepciones y turriles prestados.

const _estados = {'LLENO': 'Lleno', 'EN_USO': 'En uso', 'VACIO': 'Vacío', 'INACTIVO': 'Dado de baja'};
const _tipoPrestamo = {'PRESTAMO': 'Nos prestó', 'DEVOLUCION': 'Devolución', 'AJUSTE': 'Ajuste'};
const _tipoMovimiento = {
  'SALDO_INICIAL': 'Saldo inicial',
  'RECEPCION': 'Recepción',
  'CONSUMO_PRODUCCION': 'Producción',
  'AJUSTE': 'Ajuste',
  'ANULACION': 'Anulación',
};

final _soloDigitos = [FilteringTextInputFormatter.digitsOnly];
final _decimales = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

double? _decimal(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
String _nombre(Map<String, dynamic> d) => '${d['tipo'] == 'TANQUE' ? 'Tanque' : 'Turril'} ${d['numero']}';
String _plural(int n, String uno, String varios) => '$n ${n == 1 ? uno : varios}';

/// Mediodía en Bolivia, para que la fecha elegida no se corra un día al guardarse.
String _fechaApi(DateTime d) => '${diaApi(d)}T12:00:00-04:00';

/// [vencimiento]: para aceite que entra, desde hoy (el servidor no recibe aceite vencido).
Future<DateTime?> _elegirDia(BuildContext context, DateTime? inicial, {bool futuro = true, bool vencimiento = false}) {
  final ahora = DateTime.now();
  final desde = vencimiento ? DateTime(ahora.year, ahora.month, ahora.day) : DateTime(2020);
  final hasta = futuro ? DateTime(ahora.year + 10) : ahora;
  var inicio = inicial ?? ahora;
  if (inicio.isBefore(desde)) inicio = desde;
  if (inicio.isAfter(hasta)) inicio = hasta;
  return showDatePicker(context: context, initialDate: inicio, firstDate: desde, lastDate: hasta);
}

/// Turriles que le debemos a un proveedor (sin distinguir mayúsculas ni espacios).
int _debemosA(Map<String, dynamic>? prestamos, String proveedor) {
  final clave = proveedor.trim().toLowerCase();
  if (clave.isEmpty || prestamos == null) return 0;
  for (final p in (prestamos['proveedores'] as List? ?? const [])) {
    if ('${p['proveedor']}'.trim().toLowerCase() == clave) return aInt(p['debemos']);
  }
  return 0;
}

List<String> _proveedoresDe(Map<String, dynamic>? prestamos) => [
      for (final p in (prestamos?['proveedores'] as List? ?? const [])) '${p['proveedor']}',
    ];

/// Botones con los proveedores ya registrados, para no escribirlos con otra grafía.
class _SugerenciasProveedor extends StatelessWidget {
  const _SugerenciasProveedor({required this.proveedores, required this.elegir});

  final List<String> proveedores;
  final ValueChanged<String> elegir;

  @override
  Widget build(BuildContext context) {
    if (proveedores.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(spacing: 6, runSpacing: 4, children: [
        for (final p in proveedores) ActionChip(label: Text(p), onPressed: () => elegir(p)),
      ]),
    );
  }
}

// ─── Pantalla principal ───

class PantallaGranel extends StatefulWidget {
  const PantallaGranel({super.key});

  @override
  State<PantallaGranel> createState() => _PantallaGranelState();
}

class _PantallaGranelState extends State<PantallaGranel> {
  int _seccion = 0;

  /// Sube cada vez que algo cambia, para que las tres secciones se recarguen.
  int _version = 0;

  void _cambio() => setState(() => _version++);

  Future<void> _abrir(Widget pantalla) async {
    final cambio = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => pantalla));
    if (cambio == true) _cambio();
  }

  /// El aceite llega en turriles o en camión cisterna (que se descarga en los tanques).
  Future<void> _recibir() async {
    final cisterna = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('¿Cómo llegó el aceite?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          ListTile(
            leading: const Icon(Icons.local_shipping_outlined),
            title: const Text('En turriles'),
            subtitle: const Text('Cada turril con su número, capacidad y vencimiento'),
            onTap: () => Navigator.pop(c, false),
          ),
          ListTile(
            leading: const Icon(Icons.water_drop_outlined),
            title: const Text('En cisterna'),
            subtitle: const Text('Se descarga en uno o varios tanques'),
            onTap: () => Navigator.pop(c, true),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (cisterna == null || !mounted) return;
    await _abrir(cisterna ? const NuevaCisterna() : const NuevaRecepcion());
  }

  @override
  Widget build(BuildContext context) {
    final gestiona = usuarioDe(context).puede('granel.gestionar');
    return Scaffold(
      appBar: AppBar(title: const Text('Aceite a granel'), actions: [
        if (gestiona)
          IconButton(
            tooltip: 'Tanque / saldo inicial',
            onPressed: () => _abrir(const NuevoDeposito()),
            icon: const Icon(Icons.add_box_outlined),
          ),
      ]),
      floatingActionButton: gestiona
          ? FloatingActionButton.extended(
              onPressed: _recibir,
              icon: const Icon(Icons.local_shipping_outlined),
              label: const Text('Recibir aceite'),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 0, label: Text('Turriles y tanques', textAlign: TextAlign.center)),
                ButtonSegment(value: 1, label: Text('Recepciones')),
                ButtonSegment(value: 2, label: Text('Prestados')),
              ],
              selected: {_seccion},
              onSelectionChanged: (s) => setState(() => _seccion = s.first),
            ),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _seccion,
            children: [
              _Depositos(version: _version, abrir: _abrir, verPrestados: () => setState(() => _seccion = 2)),
              _Recepciones(version: _version),
              _Prestados(version: _version, alCambiar: _cambio),
            ],
          ),
        ),
      ]),
    );
  }
}

// ─── Turriles y tanques ───

typedef _DatosDepositos = (Map<String, dynamic>, List<Map<String, dynamic>>, Map<String, dynamic>);

class _Depositos extends StatefulWidget {
  const _Depositos({required this.version, required this.abrir, required this.verPrestados});

  final int version;
  final Future<void> Function(Widget) abrir;
  final VoidCallback verPrestados;

  @override
  State<_Depositos> createState() => _DepositosState();
}

class _DepositosState extends State<_Depositos> {
  final _vista = GlobalKey<VistaAsyncState<_DatosDepositos>>();
  final _buscar = TextEditingController();
  Timer? _espera;
  String _estado = 'DISPONIBLES';
  String _tipo = '';

  static const _filtrosEstado = {
    'DISPONIBLES': 'Con aceite',
    'LLENO': 'Llenos',
    'EN_USO': 'En uso',
    'VACIO': 'Vacíos',
    'INACTIVO': 'Dados de baja',
    '': 'Todos',
  };
  static const _filtrosTipo = {'': 'Todos', 'TURRIL': 'Turriles', 'TANQUE': 'Tanques'};

  @override
  void didUpdateWidget(_Depositos anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.version != widget.version) _vista.currentState?.recargar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _buscar.dispose();
    super.dispose();
  }

  void _filtrar(VoidCallback cambio) {
    setState(cambio);
    _vista.currentState?.recargar();
  }

  @override
  Widget build(BuildContext context) {
    return VistaAsync<_DatosDepositos>(
      key: _vista,
      cargar: () async {
        final api = apiDe(context);
        final q = _buscar.text.trim();
        final r = await Future.wait([
          api.get('/granel/resumen'),
          api.get('/granel', {
            if (_estado.isNotEmpty) 'estado': _estado,
            if (_tipo.isNotEmpty) 'tipo': _tipo,
            if (q.isNotEmpty) 'q': q,
          }),
          api.get('/granel/prestamos'),
        ]);
        return (
          (r[0] as Map).cast<String, dynamic>(),
          (r[1] as List).cast<Map<String, dynamic>>(),
          (r[2] as Map).cast<String, dynamic>(),
        );
      },
      builder: (context, datos, recargar) {
        final (resumen, depositos, prestamos) = datos;
        final debemos = aInt(prestamos['totalDebemos']);
        final conDeuda = (prestamos['proveedores'] as List? ?? const []).where((p) => aInt(p['debemos']) > 0).length;
        final porVencer = aInt(resumen['porVencer']?['cantidad']);
        final vencidos = aInt(resumen['vencidos']?['cantidad']);
        return ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 88), children: [
          Bloque(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Disponible', style: TextStyle(color: Marca.tintaSuave)),
              Text('${resumen['vista']?['texto'] ?? litros(resumen['totalLitros'])}',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Marca.verde)),
              Text(_plural(aInt(resumen['depositos']), 'depósito', 'depósitos'),
                  style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
              const SizedBox(height: 8),
              Dato('Llenos / en uso', '${aInt(resumen['llenos'])} / ${aInt(resumen['enUso'])}'),
              Dato(
                'Por vencer',
                porVencer == 0 ? '0' : '$porVencer · ${resumen['porVencer']?['vista']?['texto'] ?? ''}',
                color: porVencer > 0 ? Marca.ambar : null,
              ),
              Dato(
                'Vencidos (no usar)',
                vencidos == 0 ? '0' : '$vencidos · ${resumen['vencidos']?['vista']?['texto'] ?? ''}',
                color: vencidos > 0 ? Marca.tomate : null,
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Bloque(
            onTap: widget.verPrestados,
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Row(children: [
              const Icon(Icons.handshake_outlined, color: Marca.verdeVivo),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Turriles prestados: $debemos', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    debemos == 0
                        ? 'No le debemos turriles a ningún proveedor'
                        : 'Le debemos a ${_plural(conDeuda, 'proveedor', 'proveedores')}',
                    style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
                  ),
                ]),
              ),
              const Icon(Icons.chevron_right, color: Marca.tintaSuave),
            ]),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _buscar,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Buscar',
              hintText: 'Número o proveedor',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              suffixIcon: _buscar.text.isEmpty
                  ? null
                  : IconButton(tooltip: 'Limpiar', icon: const Icon(Icons.close), onPressed: () => _filtrar(_buscar.clear)),
            ),
            onChanged: (_) {
              setState(() {});
              _espera?.cancel();
              _espera = Timer(const Duration(milliseconds: 400), () => _vista.currentState?.recargar());
            },
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final f in _filtrosEstado.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(f.value),
                    selected: _estado == f.key,
                    onSelected: (_) => _filtrar(() => _estado = f.key),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 4),
          Wrap(spacing: 6, children: [
            for (final f in _filtrosTipo.entries)
              ChoiceChip(
                label: Text(f.value),
                selected: _tipo == f.key,
                onSelected: (_) => _filtrar(() => _tipo = f.key),
              ),
          ]),
          const SizedBox(height: 8),
          if (depositos.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: Center(child: Text('No hay turriles ni tanques en este filtro.', style: TextStyle(color: Marca.tintaSuave))),
            ),
          for (final d in depositos)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _TarjetaDeposito(d: d, onTap: () => widget.abrir(DetalleDeposito(id: '${d['id']}'))),
            ),
        ]);
      },
    );
  }
}

class _BarraSaldo extends StatelessWidget {
  const _BarraSaldo({required this.saldo, required this.capacidad, this.vencido = false});

  final double saldo;
  final double capacidad;
  final bool vencido;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: capacidad > 0 ? (saldo / capacidad).clamp(0, 1) : 0,
          minHeight: 6,
          backgroundColor: Marca.verde.withValues(alpha: 0.08),
          color: vencido ? Marca.tomate : Marca.oro,
        ),
      );
}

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
                [
                  if ('${d['proveedor'] ?? ''}'.isNotEmpty) d['proveedor'],
                  if (d['fechaVencimiento'] != null) 'vence ${dia(d['fechaVencimiento'])}',
                ].join(' · '),
                style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(litros(saldo), style: const TextStyle(fontWeight: FontWeight.w800, color: Marca.verde)),
            Text('de ${_num(capacidad)} L', style: const TextStyle(color: Marca.tintaSuave, fontSize: 12)),
          ]),
        ]),
        const SizedBox(height: 8),
        _BarraSaldo(saldo: saldo, capacidad: capacidad, vencido: d['vencido'] == true),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (d['tipo'] == 'TANQUE') const Etiqueta('Tanque', color: Marca.verde),
          Etiqueta(_estados[d['estado']] ?? '${d['estado']}', color: Etiqueta.deEstado('${d['estado']}')),
          if (d['vencido'] == true) const Etiqueta('Vencido', color: Marca.tomate),
          if (d['porVencer'] == true) Etiqueta('Vence en ${_plural(aInt(d['diasParaVencer']), 'día', 'días')}', color: Marca.ambar),
        ]),
      ]),
    );
  }
}

// ─── Detalle de un turril o tanque ───

class DetalleDeposito extends StatefulWidget {
  const DetalleDeposito({super.key, required this.id});

  final String id;

  @override
  State<DetalleDeposito> createState() => _DetalleDepositoState();
}

class _DetalleDepositoState extends State<DetalleDeposito> {
  final _vista = GlobalKey<VistaAsyncState<Map<String, dynamic>>>();
  bool _cambio = false;
  String? _titulo;

  String get _ruta => '/granel/${widget.id}';

  Future<void> _hacer(Future<Object?> Function() accion, String exito) async {
    final r = await ejecutar(context, accion, exito: exito);
    if (r != null) {
      _cambio = true;
      _vista.currentState?.recargar();
    }
  }

  Future<void> _editar(Map<String, dynamic> d) async {
    final numero = TextEditingController(text: '${d['numero']}');
    final proveedor = TextEditingController(text: '${d['proveedor'] ?? ''}');
    DateTime? vence = d['fechaVencimiento'] != null ? DateTime.tryParse('${d['fechaVencimiento']}')?.toLocal() : null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('Editar datos'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: numero, decoration: const InputDecoration(labelText: 'Número / código *')),
            const SizedBox(height: 12),
            TextField(controller: proveedor, decoration: const InputDecoration(labelText: 'Proveedor')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final x = await _elegirDia(c, vence);
                    if (x != null) setD(() => vence = x);
                  },
                  icon: const Icon(Icons.event_busy_outlined, size: 18),
                  label: Text(vence == null ? 'Sin vencimiento' : 'Vence ${dia(diaApi(vence!))}'),
                ),
              ),
              if (vence != null)
                IconButton(tooltip: 'Quitar vencimiento', onPressed: () => setD(() => vence = null), icon: const Icon(Icons.close)),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (numero.text.trim().isEmpty) return avisar(context, 'Indique el número o código', error: true);
    await _hacer(
      () => apiDe(context).patch(_ruta, {
        'numero': numero.text.trim(),
        'proveedor': proveedor.text.trim(),
        'fechaVencimiento': vence == null ? null : diaApi(vence!),
      }),
      'Datos guardados',
    );
  }

  /// Ajuste por medición: se indica cuánto aceite tiene realmente.
  Future<void> _ajustar(Map<String, dynamic> d) async {
    final actual = aNum(d['saldoLitros']);
    final capacidad = aNum(d['capacidadLitros']);
    final saldo = TextEditingController(text: _num(actual));
    final motivo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) {
          final real = _decimal(saldo.text);
          final dif = real == null ? null : real - actual;
          return AlertDialog(
            title: const Text('Ajustar saldo'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Saldo registrado: ${litros(actual)}. Indique lo que realmente tiene (medición, derrame, descarte).',
                    style: const TextStyle(color: Marca.tintaSuave)),
                const SizedBox(height: 12),
                TextField(
                  controller: saldo,
                  onChanged: (_) => setD(() {}),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: _decimales,
                  decoration: InputDecoration(
                    labelText: 'Saldo real *',
                    suffixText: 'L',
                    helperText: dif == null || dif == 0 ? 'Sin diferencia' : 'Diferencia: ${dif > 0 ? '+' : ''}${_num(dif)} L',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: motivo,
                  onChanged: (_) => setD(() {}),
                  decoration: const InputDecoration(labelText: 'Motivo *', hintText: 'Ej.: medición con varilla, derrame'),
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
              FilledButton(
                onPressed: dif == null || dif == 0 || motivo.text.trim().length < 3 ? null : () => Navigator.pop(c, true),
                child: const Text('Ajustar'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || !mounted) return;
    final valor = _decimal(saldo.text);
    if (valor == null || valor < 0) return avisar(context, 'Indique el saldo real en litros', error: true);
    if (capacidad > 0 && valor > capacidad) return avisar(context, 'No puede tener más de ${_num(capacidad)} L', error: true);
    await _hacer(
      () => apiDe(context).post('$_ruta/ajuste', {'saldoRealLitros': valor, 'motivo': motivo.text.trim()}),
      'Saldo ajustado',
    );
  }

  Future<void> _cargar(Map<String, dynamic> d) async {
    final libre = aNum(d['capacidadLitros']) - aNum(d['saldoLitros']);
    final cantidad = TextEditingController();
    final obs = TextEditingController();
    DateTime? vence;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text('Cargar ${_nombre(d)}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: cantidad,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: _decimales,
                decoration: InputDecoration(labelText: 'Litros *', suffixText: 'L', helperText: 'Espacio libre: ${_num(libre)} L'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final x = await _elegirDia(c, vence, vencimiento: true);
                  if (x != null) setD(() => vence = x);
                },
                icon: const Icon(Icons.event_busy_outlined, size: 18),
                label: Text(vence == null ? 'Vencimiento del aceite' : 'Vence ${dia(diaApi(vence!))}'),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('El tanque vence con lo más antiguo.', style: TextStyle(fontSize: 12, color: Marca.tintaSuave)),
              ),
              const SizedBox(height: 12),
              TextField(controller: obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Registrar carga')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final n = _decimal(cantidad.text);
    if (n == null || n <= 0) return avisar(context, 'Indique los litros cargados', error: true);
    if (n > libre) return avisar(context, 'Solo hay espacio para ${_num(libre)} L', error: true);
    await _hacer(
      () => apiDe(context).post('$_ruta/carga', {
        'litros': n,
        if (vence != null) 'fechaVencimiento': diaApi(vence!),
        if (obs.text.trim().isNotEmpty) 'observacion': obs.text.trim(),
      }),
      'Carga registrada',
    );
  }

  Future<void> _darDeBaja(Map<String, dynamic> d) async {
    final saldo = aNum(d['saldoLitros']);
    if (saldo > 0) {
      return avisar(context, 'Todavía tiene ${litros(saldo)}: si se descartan, primero ajuste el saldo a 0.', error: true);
    }
    if (!await confirmar(context, 'Dar de baja ${_nombre(d)}', 'Deja de aparecer en producción.', si: 'Dar de baja')) return;
    if (!mounted) return;
    await _hacer(() => apiDe(context).patch(_ruta, {'activo': false}), 'Dado de baja');
  }

  Widget _contenido(BuildContext context, Map<String, dynamic> d) {
    final gestiona = usuarioDe(context).puede('granel.gestionar');
    final activo = d['estado'] != 'INACTIVO';
    final saldo = aNum(d['saldoLitros']);
    final capacidad = aNum(d['capacidadLitros']);
    final dias = d['diasParaVencer'];
    final movimientos = (d['movimientos'] as List? ?? const []).cast<Map<String, dynamic>>().reversed.toList();
    final usos = (d['usos'] as List? ?? const []).cast<Map<String, dynamic>>();
    final boton = OutlinedButton.styleFrom(visualDensity: VisualDensity.compact);
    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
      Bloque(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('${litros(saldo)} de ${_num(capacidad)} L',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Marca.verde)),
            ),
            if (d['tipo'] == 'TANQUE') ...[const Etiqueta('Tanque', color: Marca.verde), const SizedBox(width: 6)],
            Etiqueta(_estados[d['estado']] ?? '${d['estado']}', color: Etiqueta.deEstado('${d['estado']}')),
          ]),
          if ('${d['vista']?['texto'] ?? ''}'.isNotEmpty)
            Text('${d['vista']['texto']}', style: const TextStyle(color: Marca.tintaSuave)),
          const SizedBox(height: 8),
          _BarraSaldo(saldo: saldo, capacidad: capacidad, vencido: d['vencido'] == true),
        ]),
      ),
      if (d['vencido'] == true && saldo > 0)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Bloque(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              Icon(Icons.warning_amber_rounded, color: Marca.tomate),
              SizedBox(width: 10),
              Expanded(
                child: Text('Vencido: no se sugiere para producción. Ajuste su saldo a 0 si se descarta.',
                    style: TextStyle(color: Marca.tomate, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ),
      if (gestiona)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            if (activo) ...[
              OutlinedButton.icon(style: boton, onPressed: () => _editar(d), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Editar')),
              OutlinedButton.icon(style: boton, onPressed: () => _ajustar(d), icon: const Icon(Icons.straighten, size: 18), label: const Text('Ajustar saldo')),
              if (d['tipo'] == 'TANQUE')
                OutlinedButton.icon(
                  style: boton,
                  onPressed: () => _cargar(d),
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: const Text('Cargar tanque'),
                ),
              OutlinedButton.icon(
                style: boton.copyWith(foregroundColor: const WidgetStatePropertyAll(Marca.tomate)),
                onPressed: () => _darDeBaja(d),
                icon: const Icon(Icons.block, size: 18),
                label: const Text('Dar de baja'),
              ),
            ] else
              OutlinedButton.icon(
                style: boton,
                onPressed: () => _hacer(() => apiDe(context).patch(_ruta, {'activo': true}), 'Reactivado'),
                icon: const Icon(Icons.restore, size: 18),
                label: const Text('Reactivar'),
              ),
          ]),
        ),
      const SizedBox(height: 12),
      Bloque(
        child: Column(children: [
          Dato('Insumo', '${d['insumo']?['nombre'] ?? '—'}'),
          Dato('Proveedor', '${d['proveedor'] ?? ''}'.isEmpty ? '—' : '${d['proveedor']}'),
          Dato(
            'Vence',
            d['fechaVencimiento'] == null
                ? '—'
                : '${dia(d['fechaVencimiento'])}'
                    '${d['vencido'] == true ? ' · vencido' : dias != null ? ' · en ${_plural(aInt(dias), 'día', 'días')}' : ''}',
            color: d['vencido'] == true ? Marca.tomate : (dias != null && aInt(dias) <= 30 ? Marca.ambar : null),
          ),
          Dato('Recibido', d['fechaRecepcion'] == null ? '—' : dia(d['fechaRecepcion'])),
          Dato('Recibido por', '${d['recibidoPor']?['nombre'] ?? '—'}'),
          Dato('Registrado por', '${d['registradoPor']?['nombre'] ?? '—'}'),
        ]),
      ),
      const Titulo('Movimientos'),
      if (movimientos.isEmpty) const Text('Sin movimientos.', style: TextStyle(color: Marca.tintaSuave)),
      for (final m in movimientos)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Bloque(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m['recepcionCisterna'] != null ? 'Cisterna' : '${_tipoMovimiento[m['tipo']] ?? m['tipo']}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    [
                      fechaHora(m['fecha']),
                      if (m['usuario']?['nombre'] != null) m['usuario']['nombre'],
                      if (m['recepcionCisterna'] != null) ...[
                        '${m['recepcionCisterna']['proveedor']}',
                        if ('${m['recepcionCisterna']['placa'] ?? ''}'.isNotEmpty) 'placa ${m['recepcionCisterna']['placa']}',
                      ],
                      if (m['produccion']?['lote']?['codigo'] != null)
                        'Lote ${m['produccion']['lote']['codigo']}'
                      else if ('${m['observacion'] ?? ''}'.isNotEmpty)
                        m['observacion'],
                    ].join(' · '),
                    style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(
                  '${aNum(m['litros']) > 0 ? '+' : ''}${_num(aNum(m['litros']))} L',
                  style: TextStyle(fontWeight: FontWeight.w800, color: aNum(m['litros']) < 0 ? Marca.tomate : Marca.verdeVivo),
                ),
                Text('saldo ${_num(aNum(m['saldo']))} L', style: const TextStyle(color: Marca.tintaSuave, fontSize: 12)),
              ]),
            ]),
          ),
        ),
      const Titulo('Producciones que lo usaron'),
      if (usos.isEmpty) const Text('Todavía no se usó en producción.', style: TextStyle(color: Marca.tintaSuave)),
      for (final x in usos)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Bloque(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${x['produccion']?['producto']?['nombre'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    'Lote ${x['produccion']?['lote']?['codigo'] ?? '—'}'
                    '${x['produccion']?['fecha'] != null ? ' · ${dia(x['produccion']['fecha'])}' : ''}',
                    style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
                  ),
                ]),
              ),
              if (x['produccion']?['estado'] == 'ANULADA') ...[const Etiqueta('Anulada', color: Marca.tomate), const SizedBox(width: 8)],
              Text(litros(x['litros']), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho) Navigator.pop(context, _cambio);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_titulo ?? 'Turril o tanque')),
        body: VistaAsync<Map<String, dynamic>>(
          key: _vista,
          cargar: () async {
            final d = ((await apiDe(context).get(_ruta)) as Map).cast<String, dynamic>();
            if (mounted) setState(() => _titulo = _nombre(d));
            return d;
          },
          builder: (context, d, _) => _contenido(context, d),
        ),
      ),
    );
  }
}

// ─── Alta de tanque o turril con saldo inicial ───

class NuevoDeposito extends StatefulWidget {
  const NuevoDeposito({super.key});

  @override
  State<NuevoDeposito> createState() => _NuevoDepositoState();
}

class _NuevoDepositoState extends State<NuevoDeposito> {
  final _numero = TextEditingController();
  final _proveedor = TextEditingController();
  final _capacidad = TextEditingController();
  final _saldo = TextEditingController(text: '0');
  String _tipo = 'TANQUE';
  DateTime? _vence;
  double? _litrosPorTurril;

  @override
  void initState() {
    super.initState();
    apiDe(context).get('/granel/resumen').then((r) {
      if (mounted) setState(() => _litrosPorTurril = aNum((r as Map)['litrosPorTurril']));
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [_numero, _proveedor, _capacidad, _saldo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    final vacio = _capacidad.text.trim().isEmpty;
    final capacidad = vacio ? null : _decimal(_capacidad.text);
    final saldo = _saldo.text.trim().isEmpty ? 0.0 : _decimal(_saldo.text);
    if (_numero.text.trim().isEmpty) return avisar(context, 'Indique el número o código', error: true);
    if (!vacio && (capacidad == null || capacidad <= 0)) return avisar(context, 'La capacidad debe ser mayor a 0', error: true);
    if (_tipo == 'TANQUE' && capacidad == null) return avisar(context, 'Indique la capacidad real del tanque', error: true);
    if (saldo == null || saldo < 0) return avisar(context, 'El saldo actual no es válido', error: true);
    final limite = capacidad ?? _litrosPorTurril;
    if (limite != null && saldo > limite) return avisar(context, 'El saldo supera la capacidad (${_num(limite)} L)', error: true);
    if (_tipo == 'TURRIL' && saldo > 0 && _vence == null) {
      return avisar(context, 'Indique la fecha de vencimiento del turril', error: true);
    }
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/granel', {
        'tipo': _tipo,
        'numero': _numero.text.trim(),
        'proveedor': _proveedor.text.trim(),
        'saldoInicialLitros': saldo,
        'capacidadLitros': ?capacidad,
        if (_vence != null) 'fechaVencimiento': diaApi(_vence!),
      }),
      exito: _tipo == 'TANQUE' ? 'Tanque registrado' : 'Turril registrado',
    );
    if (r != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final tanque = _tipo == 'TANQUE';
    return Scaffold(
      appBar: AppBar(title: const Text('Tanque o saldo inicial')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
        const Text(
          'Para la puesta en marcha (turriles que ya estaban en planta) o para registrar un tanque. '
          'Las compras nuevas se registran como recepción.',
          style: TextStyle(color: Marca.tintaSuave),
        ),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'TANQUE', label: Text('Tanque'), icon: Icon(Icons.propane_tank_outlined)),
            ButtonSegment(value: 'TURRIL', label: Text('Turril'), icon: Icon(Icons.oil_barrel_outlined)),
          ],
          selected: {_tipo},
          onSelectionChanged: (s) => setState(() => _tipo = s.first),
        ),
        const SizedBox(height: 12),
        TextField(controller: _numero, decoration: const InputDecoration(labelText: 'Número / código *')),
        const SizedBox(height: 12),
        TextField(controller: _proveedor, decoration: const InputDecoration(labelText: 'Proveedor')),
        const SizedBox(height: 12),
        TextField(
          controller: _capacidad,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: _decimales,
          decoration: InputDecoration(
            labelText: tanque ? 'Capacidad *' : 'Capacidad',
            suffixText: 'L',
            helperText: tanque
                ? 'Indique la capacidad real del tanque.'
                : _litrosPorTurril != null
                    ? 'Vacío = ${_num(_litrosPorTurril!)} L'
                    : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _saldo,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: _decimales,
          decoration: const InputDecoration(labelText: 'Saldo actual', suffixText: 'L'),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final d = await _elegirDia(context, _vence, vencimiento: true);
                if (d != null) setState(() => _vence = d);
              },
              icon: const Icon(Icons.event_busy_outlined),
              label: Text(_vence == null ? 'Vencimiento${tanque ? ' (opcional)' : ''}' : 'Vence ${dia(diaApi(_vence!))}'),
            ),
          ),
          if (_vence != null)
            IconButton(tooltip: 'Quitar vencimiento', onPressed: () => setState(() => _vence = null), icon: const Icon(Icons.close)),
        ]),
        if (!tanque)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Obligatorio si el turril tiene aceite.', style: TextStyle(fontSize: 12, color: Marca.tintaSuave)),
          ),
      ]),
      bottomNavigationBar: BarraAccion(texto: tanque ? 'Registrar tanque' : 'Registrar turril', icono: Icons.check, onPressed: _guardar),
    );
  }
}

// ─── Recepción de turriles ───

final _numeroTurril = RegExp(r'^(.*?)(\d+)$');

/// Reparte números desde [primero] en orden, saltando los escritos a mano (igual que el servidor).
String Function() _numerador(String primero, [Iterable<String> evitar = const []]) {
  final m = _numeroTurril.firstMatch(primero.trim());
  final prefijo = m?.group(1) ?? '${primero.trim()}-';
  final ancho = m?.group(2)!.length ?? 3;
  var n = m != null ? int.parse(m.group(2)!) : 1;
  final ocupados = {for (final x in evitar) x.trim().toUpperCase()};
  return () {
    String numero;
    do {
      numero = '$prefijo${'${n++}'.padLeft(ancho, '0')}'.toUpperCase();
    } while (ocupados.contains(numero));
    ocupados.add(numero);
    return numero;
  };
}

class _FilaTurril {
  _FilaTurril({this.vence, String numero = '', String litros = '', String capacidad = ''})
      : numero = TextEditingController(text: numero),
        litros = TextEditingController(text: litros),
        capacidad = TextEditingController(text: capacidad);

  /// Vacío = se asigna el siguiente número libre.
  final TextEditingController numero;
  final TextEditingController litros;

  /// Litros que le caben (varía: 200, 250...). Obligatoria.
  final TextEditingController capacidad;
  DateTime? vence;

  void dispose() {
    numero.dispose();
    litros.dispose();
    capacidad.dispose();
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
  // Carga rápida
  final _cantidad = TextEditingController(text: '1');
  final _primerNumero = TextEditingController();
  final _litrosComun = TextEditingController();
  final _capacidadComun = TextEditingController();
  DateTime? _venceComun;

  final _filas = [_FilaTurril()];
  DateTime _fecha = DateTime.now();
  bool _guardando = false;
  Map<String, dynamic>? _prestamos;
  String? _siguienteNumero;
  List<Map<String, dynamic>> _usuarios = const [];
  String? _recibidoPor;

  @override
  void initState() {
    super.initState();
    final api = apiDe(context);
    // Cuánto le debemos a cada proveedor, para mostrar cómo queda la cuenta
    api.get('/granel/prestamos').then((r) {
      if (mounted) setState(() => _prestamos = (r as Map).cast<String, dynamic>());
    }).catchError((_) {});
    // Para mostrar qué número le tocará a cada turril
    api.get('/granel/resumen').then((r) {
      final n = (r as Map)['siguienteNumero'];
      if (mounted && n is String) setState(() => _siguienteNumero = n);
    }).catchError((_) {});
    if (usuarioDe(context).puede('operaciones.a_nombre_de')) {
      api.get('/usuarios/opciones', {'rol': 'ALMACENERO,ADMINISTRADOR'}).then((r) {
        if (mounted) setState(() => _usuarios = (r as List).cast<Map<String, dynamic>>());
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    for (final c in [_proveedor, _obs, _propios, _devueltos, _cantidad, _primerNumero, _litrosComun, _capacidadComun]) {
      c.dispose();
    }
    for (final f in _filas) {
      f.dispose();
    }
    super.dispose();
  }

  /// Cambia las filas y libera los controladores quitados cuando ya no se muestran.
  void _cambiarFilas(void Function() cambio, List<_FilaTurril> quitadas) {
    setState(cambio);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final f in quitadas) {
        f.dispose();
      }
    });
  }

  /// Genera N filas con el mismo vencimiento, litros y capacidad. Sin primer número, se numeran solas.
  void _generar() {
    final n = int.tryParse(_cantidad.text) ?? 0;
    if (n < 1 || n > 200) return avisar(context, 'La cantidad debe estar entre 1 y 200', error: true);
    final texto = _primerNumero.text.trim();
    final siguiente = texto.isEmpty ? null : _numerador(texto);
    final litrosTxt = _litrosComun.text.trim();
    final capacidadTxt = _capacidadComun.text.trim();
    final nuevas = [
      for (var i = 0; i < n; i++)
        _FilaTurril(
          numero: siguiente?.call() ?? '',
          vence: _venceComun,
          litros: litrosTxt,
          capacidad: capacidadTxt,
        ),
    ];
    final viejas = List.of(_filas);
    _cambiarFilas(() {
      _filas
        ..clear()
        ..addAll(nuevas);
    }, viejas);
    FocusScope.of(context).unfocus();
  }

  void _quitar(_FilaTurril f) {
    _cambiarFilas(() {
      _filas.remove(f);
      if (_filas.isEmpty) _filas.add(_FilaTurril());
    }, [f]);
  }

  /// Número que le tocará a cada fila sin número (el servidor lo confirma al guardar).
  List<String?> get _automaticos {
    final proximo = _siguienteNumero == null
        ? null
        : _numerador(_siguienteNumero!, [for (final f in _filas) if (f.numero.text.trim().isNotEmpty) f.numero.text]);
    return [for (final f in _filas) f.numero.text.trim().isEmpty ? proximo?.call() : null];
  }

  int? get _nPropios => int.tryParse(_propios.text);
  int get _nDevueltos => int.tryParse(_devueltos.text) ?? 0;
  int get _debemosAntes => _debemosA(_prestamos, _proveedor.text);

  Future<void> _guardar() async {
    if (_proveedor.text.trim().isEmpty) return avisar(context, 'Indique el proveedor', error: true);
    final numeros = <String>{};
    final automaticos = _automaticos;
    for (final (i, f) in _filas.indexed) {
      final escrito = f.numero.text.trim().toUpperCase();
      final numero = escrito.isNotEmpty ? escrito : automaticos[i] ?? 'de la fila ${i + 1}';
      if (escrito.isNotEmpty && !numeros.add(escrito)) return avisar(context, 'El número $escrito está repetido', error: true);
      if (f.vence == null) return avisar(context, 'Turril $numero: falta la fecha de vencimiento', error: true);
      final c = _decimal(f.capacidad.text);
      if (c == null || c <= 0) {
        return avisar(context, 'Turril $numero: indique su capacidad (200 L, 250 L...)', error: true);
      }
      final l = _decimal(f.litros.text);
      if (f.litros.text.trim().isNotEmpty && (l == null || l <= 0)) {
        return avisar(context, 'Turril $numero: los litros deben ser mayores a 0', error: true);
      }
      if (l != null && l > c) {
        return avisar(context, 'Turril $numero: no puede tener más de ${_num(c)} L (su capacidad)', error: true);
      }
    }
    final propios = _nPropios;
    if (propios == null) return avisar(context, 'Indique cuántos de estos turriles son nuestros', error: true);
    if (propios > _filas.length) {
      return avisar(context, 'Los propios no pueden ser más que los ${_filas.length} turriles recibidos', error: true);
    }
    final puedeLlevar = _debemosAntes + _filas.length - propios;
    if (_nDevueltos > puedeLlevar) {
      return avisar(context, 'Solo le debemos $puedeLlevar turriles; no puede llevarse $_nDevueltos', error: true);
    }
    final turriles = [
      for (final f in _filas)
        {
          if (f.numero.text.trim().isNotEmpty) 'numero': f.numero.text.trim(),
          'fechaVencimiento': diaApi(f.vence!),
          'litros': ?_decimal(f.litros.text),
          'capacidadLitros': ?_decimal(f.capacidad.text),
        },
    ];
    setState(() => _guardando = true);
    final ok = await ejecutar(
      context,
      () => apiDe(context).post('/granel/recepciones', {
        'proveedor': _proveedor.text.trim(),
        'fechaRecepcion': _fechaApi(_fecha),
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
        'recibidoPorId': ?_recibidoPor,
        'propios': propios,
        if (_nDevueltos > 0) 'devueltos': _nDevueltos,
        'turriles': turriles,
      }),
      exito: 'Recepción registrada',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok != null) Navigator.pop(context, true);
  }

  Widget _cuenta() {
    if (_proveedor.text.trim().isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text('Indique el proveedor para llevar la cuenta de sus turriles.',
            style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave)),
      );
    }
    final propios = _nPropios;
    if (propios == null) return const SizedBox.shrink();
    final prestados = _filas.length - propios;
    final despues = _debemosAntes + prestados - _nDevueltos;
    final texto = prestados < 0
        ? 'Los propios no pueden ser más que los ${_filas.length} turriles recibidos.'
        : despues < 0
            ? 'Solo le debemos ${_debemosAntes + prestados} turriles; no puede llevarse $_nDevueltos.'
            : 'Nos presta $prestados · le debíamos $_debemosAntes · le deberemos $despues turriles.';
    final error = prestados < 0 || despues < 0;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(texto, style: TextStyle(fontWeight: FontWeight.w600, color: error ? Marca.tomate : Marca.verdeVivo)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final conocidos = _proveedoresDe(_prestamos);
    final automaticos = _automaticos;
    return Scaffold(
      appBar: AppBar(title: const Text('Recepción de turriles')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
        TextField(
          controller: _proveedor,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Proveedor *'),
        ),
        if (_proveedor.text.trim().isEmpty)
          _SugerenciasProveedor(proveedores: conocidos, elegir: (p) => setState(() => _proveedor.text = p)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final d = await _elegirDia(context, _fecha, futuro: false);
            if (d != null) setState(() => _fecha = d);
          },
          icon: const Icon(Icons.event),
          label: Text('Recibido el ${dia(diaApi(_fecha))}'),
        ),
        if (_usuarios.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            initialValue: _recibidoPor,
            decoration: const InputDecoration(labelText: 'Recibido por'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Yo mismo')),
              for (final x in _usuarios)
                if ('${x['id']}' != usuarioDe(context).id) DropdownMenuItem(value: '${x['id']}', child: Text('${x['nombre']}')),
            ],
            onChanged: (v) => setState(() => _recibidoPor = v),
          ),
        ],
        const Titulo('Carga rápida'),
        Bloque(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Genera varios turriles con el mismo vencimiento, litros y capacidad.',
                style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave)),
            const SizedBox(height: 10),
            Row(children: [
              SizedBox(
                width: 96,
                child: TextField(
                  controller: _cantidad,
                  keyboardType: TextInputType.number,
                  inputFormatters: _soloDigitos,
                  decoration: const InputDecoration(labelText: 'Cantidad', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _primerNumero,
                  decoration: const InputDecoration(labelText: 'Primer número', hintText: 'Automático', isDense: true),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final d = await _elegirDia(context, _venceComun, vencimiento: true);
                    if (d != null) setState(() => _venceComun = d);
                  },
                  icon: const Icon(Icons.event_busy_outlined, size: 18),
                  label: Text(_venceComun == null ? 'Vencimiento' : 'Vence ${dia(diaApi(_venceComun!))}'),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _litrosComun,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: _decimales,
                  decoration: const InputDecoration(labelText: 'Litros c/u', hintText: 'Lleno', suffixText: 'L', isDense: true),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _capacidadComun,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: _decimales,
              decoration: const InputDecoration(
                labelText: 'Capacidad c/u *',
                hintText: 'Ej.: 200, 250',
                helperText: 'Cuántos litros le caben a cada turril',
                suffixText: 'L',
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(onPressed: _generar, icon: const Icon(Icons.playlist_add), label: const Text('Generar filas')),
          ]),
        ),
        Titulo('Turriles (${_filas.length})'),
        for (final (i, f) in _filas.indexed)
          Padding(
            key: ObjectKey(f),
            padding: const EdgeInsets.only(bottom: 8),
            child: Bloque(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: f.numero,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Turril ${i + 1} · número',
                        hintText: automaticos[i] != null ? '${automaticos[i]} (automático)' : 'Automático',
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: f.litros,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: _decimales,
                      decoration: const InputDecoration(labelText: 'Litros', hintText: 'Lleno', suffixText: 'L', isDense: true),
                    ),
                  ),
                  IconButton(tooltip: 'Quitar', onPressed: () => _quitar(f), icon: const Icon(Icons.delete_outline)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final d = await _elegirDia(context, f.vence, vencimiento: true);
                        if (d != null) setState(() => f.vence = d);
                      },
                      icon: const Icon(Icons.event_busy_outlined, size: 18),
                      label: Text(f.vence == null ? 'Vencimiento *' : 'Vence ${dia(diaApi(f.vence!))}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 112,
                    child: TextField(
                      controller: f.capacidad,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: _decimales,
                      decoration: const InputDecoration(labelText: 'Capacidad *', suffixText: 'L', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 40),
                ]),
              ]),
            ),
          ),
        if (_filas.length < 200)
          OutlinedButton.icon(
            onPressed: () => setState(() => _filas.add(_FilaTurril(
                  vence: _filas.last.vence,
                  litros: _filas.last.litros.text,
                  capacidad: _filas.last.capacidad.text,
                ))),
            icon: const Icon(Icons.add),
            label: const Text('Agregar turril'),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'El número se asigna solo${_siguienteNumero != null ? ' (sigue el $_siguienteNumero)' : ''}; '
            'escríbalo solo si el turril ya trae uno. Indique la capacidad de cada turril. Litros sin llenar = turril lleno.',
            style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
          ),
        ),
        const Titulo('Turriles propios y prestados'),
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
        TextField(controller: _obs, maxLines: 2, minLines: 1, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
      ]),
      bottomNavigationBar: BarraAccion(
        texto: _guardando ? 'Guardando…' : 'Registrar ${_plural(_filas.length, 'turril', 'turriles')}',
        icono: Icons.check,
        onPressed: _guardando ? null : _guardar,
      ),
    );
  }
}

// ─── Recepción de cisterna ───

class _FilaTanque {
  _FilaTanque() : litros = TextEditingController();

  String? depositoId;
  final TextEditingController litros;

  void dispose() => litros.dispose();
}

/// Camión cisterna que se descarga en uno o varios tanques (sin pasar el espacio libre de cada uno).
class NuevaCisterna extends StatefulWidget {
  const NuevaCisterna({super.key});

  @override
  State<NuevaCisterna> createState() => _NuevaCisternaState();
}

class _NuevaCisternaState extends State<NuevaCisterna> {
  final _proveedor = TextEditingController();
  final _placa = TextEditingController();
  final _obs = TextEditingController();
  final _filas = [_FilaTanque()];
  DateTime _fecha = DateTime.now();
  DateTime? _vence;
  bool _guardando = false;
  Map<String, dynamic>? _prestamos;
  List<Map<String, dynamic>>? _tanques;
  Object? _errorTanques;
  List<Map<String, dynamic>> _usuarios = const [];
  String? _recibidoPor;

  @override
  void initState() {
    super.initState();
    final api = apiDe(context);
    _cargarTanques();
    // Solo para sugerir los proveedores ya registrados
    api.get('/granel/prestamos').then((r) {
      if (mounted) setState(() => _prestamos = (r as Map).cast<String, dynamic>());
    }).catchError((_) {});
    if (usuarioDe(context).puede('operaciones.a_nombre_de')) {
      api.get('/usuarios/opciones', {'rol': 'ALMACENERO,ADMINISTRADOR'}).then((r) {
        if (mounted) setState(() => _usuarios = (r as List).cast<Map<String, dynamic>>());
      }).catchError((_) {});
    }
  }

  Future<void> _cargarTanques() async {
    setState(() => _errorTanques = null);
    try {
      final r = await apiDe(context).get('/granel', {'tipo': 'TANQUE'});
      if (!mounted) return;
      setState(() => _tanques = [
            for (final t in (r as List).cast<Map<String, dynamic>>())
              if (t['estado'] != 'INACTIVO') t,
          ]);
    } catch (e) {
      if (mounted) setState(() => _errorTanques = e);
    }
  }

  @override
  void dispose() {
    for (final c in [_proveedor, _placa, _obs]) {
      c.dispose();
    }
    for (final f in _filas) {
      f.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic>? _tanque(String? id) {
    for (final t in _tanques ?? const <Map<String, dynamic>>[]) {
      if (t['id'] == id) return t;
    }
    return null;
  }

  double _libre(Map<String, dynamic> t) {
    final l = aNum(t['capacidadLitros']) - aNum(t['saldoLitros']);
    return l < 0 ? 0 : l;
  }

  double get _total => _filas.fold(0, (a, f) => a + (_decimal(f.litros.text) ?? 0));

  void _quitar(_FilaTanque f) {
    setState(() => _filas.remove(f));
    WidgetsBinding.instance.addPostFrameCallback((_) => f.dispose());
  }

  Future<void> _guardar() async {
    if (_proveedor.text.trim().isEmpty) return avisar(context, 'Indique el proveedor', error: true);
    if (_vence == null) return avisar(context, 'Indique la fecha de vencimiento del aceite', error: true);
    final usados = <String>{};
    for (final (i, f) in _filas.indexed) {
      final t = _tanque(f.depositoId);
      if (t == null) return avisar(context, 'Fila ${i + 1}: elija el tanque', error: true);
      if (!usados.add('${t['id']}')) return avisar(context, 'El tanque ${t['numero']} está repetido', error: true);
      final l = _decimal(f.litros.text);
      if (l == null || l <= 0) return avisar(context, 'Tanque ${t['numero']}: los litros deben ser mayores a 0', error: true);
      if (l > _libre(t)) {
        return avisar(context, 'Al tanque ${t['numero']} solo le caben ${_num(_libre(t))} L: reparta el resto en otro tanque',
            error: true);
      }
    }
    setState(() => _guardando = true);
    final ok = await ejecutar(
      context,
      () => apiDe(context).post('/granel/cisternas', {
        'proveedor': _proveedor.text.trim(),
        if (_placa.text.trim().isNotEmpty) 'placa': _placa.text.trim(),
        'fechaRecepcion': _fechaApi(_fecha),
        'fechaVencimiento': diaApi(_vence!),
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
        'recibidoPorId': ?_recibidoPor,
        'tanques': [
          for (final f in _filas) {'depositoId': f.depositoId, 'litros': _decimal(f.litros.text)},
        ],
      }),
      exito: 'Cisterna registrada',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok != null) Navigator.pop(context, true);
  }

  Widget _filaTanque(int i, _FilaTanque f) {
    final tanques = _tanques!;
    final otros = {for (final x in _filas) if (x != f && x.depositoId != null) x.depositoId};
    final t = _tanque(f.depositoId);
    final l = _decimal(f.litros.text);
    final pasa = t != null && l != null && l > _libre(t);
    return Padding(
      key: ObjectKey(f),
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloque(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: f.depositoId,
                isExpanded: true,
                decoration: InputDecoration(labelText: 'Tanque ${i + 1} *', isDense: true),
                items: [
                  for (final x in tanques)
                    if (!otros.contains(x['id']))
                      DropdownMenuItem(
                        value: '${x['id']}',
                        child: Text('${x['numero']} · libre ${_num(_libre(x))} L', overflow: TextOverflow.ellipsis),
                      ),
                ],
                onChanged: (v) => setState(() => f.depositoId = v),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 104,
              child: TextField(
                controller: f.litros,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: _decimales,
                decoration: const InputDecoration(labelText: 'Litros *', suffixText: 'L', isDense: true),
              ),
            ),
            IconButton(tooltip: 'Quitar', onPressed: _filas.length == 1 ? null : () => _quitar(f), icon: const Icon(Icons.delete_outline)),
          ]),
          if (t != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Expanded(
                  child: Text(
                    pasa
                        ? 'Solo caben ${_num(_libre(t))} L en ${t['numero']}'
                        : 'Tiene ${_num(aNum(t['saldoLitros']))} de ${_num(aNum(t['capacidadLitros']))} L · libre ${_num(_libre(t))} L',
                    style: TextStyle(fontSize: 12.5, color: pasa ? Marca.tomate : Marca.tintaSuave, fontWeight: pasa ? FontWeight.w600 : null),
                  ),
                ),
                if (!pasa && _libre(t) > 0 && l != _libre(t))
                  TextButton(
                    onPressed: () => setState(() => f.litros.text = _num(_libre(t))),
                    child: const Text('Llenarlo'),
                  ),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _tanquesUi() {
    if (_errorTanques != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('No se pudieron cargar los tanques.', style: TextStyle(color: Marca.tomate)),
        TextButton.icon(onPressed: _cargarTanques, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
      ]);
    }
    final tanques = _tanques;
    if (tanques == null) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
    if (tanques.isEmpty) {
      return const Text('No hay tanques registrados. Créelos con «Tanque / saldo inicial».', style: TextStyle(color: Marca.tomate));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, f) in _filas.indexed) _filaTanque(i, f),
      if (_filas.length < tanques.length)
        OutlinedButton.icon(
          onPressed: () => setState(() => _filas.add(_FilaTanque())),
          icon: const Icon(Icons.add),
          label: const Text('Otro tanque'),
        ),
      const Padding(
        padding: EdgeInsets.only(top: 4),
        child: Text('Si no entra todo en un tanque, reparta los litros en varios.', style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave)),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final conocidos = _proveedoresDe(_prestamos);
    final total = _total;
    return Scaffold(
      appBar: AppBar(title: const Text('Recepción de cisterna')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
        TextField(
          controller: _proveedor,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Proveedor *'),
        ),
        if (_proveedor.text.trim().isEmpty)
          _SugerenciasProveedor(proveedores: conocidos, elegir: (p) => setState(() => _proveedor.text = p)),
        const SizedBox(height: 12),
        TextField(
          controller: _placa,
          textCapitalization: TextCapitalization.characters,
          maxLength: 20,
          decoration: const InputDecoration(labelText: 'Placa de la cisterna', hintText: 'Ej.: 1234-ABC', counterText: ''),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final d = await _elegirDia(context, _fecha, futuro: false);
                if (d != null) setState(() => _fecha = d);
              },
              icon: const Icon(Icons.event),
              label: Text('Recibido el ${dia(diaApi(_fecha))}'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final d = await _elegirDia(context, _vence, vencimiento: true);
                if (d != null) setState(() => _vence = d);
              },
              icon: const Icon(Icons.event_busy_outlined),
              label: Text(_vence == null ? 'Vencimiento *' : 'Vence ${dia(diaApi(_vence!))}'),
            ),
          ),
        ]),
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text('Cada tanque vence con lo más antiguo que contiene.', style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave)),
        ),
        if (_usuarios.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            initialValue: _recibidoPor,
            decoration: const InputDecoration(labelText: 'Recibido por'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Yo mismo')),
              for (final x in _usuarios)
                if ('${x['id']}' != usuarioDe(context).id) DropdownMenuItem(value: '${x['id']}', child: Text('${x['nombre']}')),
            ],
            onChanged: (v) => setState(() => _recibidoPor = v),
          ),
        ],
        const Titulo('¿En qué tanques se descargó?'),
        _tanquesUi(),
        const SizedBox(height: 12),
        TextField(
          controller: _obs,
          maxLines: 2,
          minLines: 1,
          decoration: const InputDecoration(labelText: 'Observación (opcional)', hintText: 'Ej.: nº de guía, litros según guía'),
        ),
      ]),
      bottomNavigationBar: BarraAccion(
        texto: _guardando ? 'Guardando…' : 'Registrar ${_num(total)} L',
        icono: Icons.check,
        onPressed: _guardando || _tanques == null || _tanques!.isEmpty ? null : _guardar,
      ),
    );
  }
}

// ─── Recepciones ───

class _Recepciones extends StatefulWidget {
  const _Recepciones({required this.version});

  final int version;

  @override
  State<_Recepciones> createState() => _RecepcionesState();
}

class _RecepcionesState extends State<_Recepciones> {
  final _vista = GlobalKey<VistaAsyncState<List<Map<String, dynamic>>>>();

  @override
  void didUpdateWidget(_Recepciones anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.version != widget.version) _vista.currentState?.recargar();
  }

  @override
  Widget build(BuildContext context) {
    return VistaAsync<List<Map<String, dynamic>>>(
      key: _vista,
      cargar: () async => ((await apiDe(context).get('/granel/recepciones')) as List).cast<Map<String, dynamic>>(),
      builder: (context, lista, _) => lista.isEmpty
          ? ListView(children: const [
              SizedBox(height: 80),
              Mensaje(icono: Icons.history, texto: 'Aún no hay recepciones.'),
            ])
          : ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 88), children: [
              for (final r in lista)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Bloque(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${r['proveedor'] ?? ''}'.isEmpty ? 'Sin proveedor' : '${r['proveedor']}',
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('${dia(r['fecha'])}${r['recibidoPor'] != null ? ' · ${r['recibidoPor']}' : ''}',
                                style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
                          ]),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(r['tipo'] == 'CISTERNA' ? 'Cisterna' : _plural(aInt(r['turriles']), 'turril', 'turriles'),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${r['vista']?['texto'] ?? ''}', style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
                        ]),
                      ]),
                      if (r['tipo'] == 'CISTERNA') ...[
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          if ('${r['placa'] ?? ''}'.isNotEmpty) Etiqueta('Placa ${r['placa']}', color: Marca.tintaSuave),
                          for (final t in (r['tanques'] as List? ?? const []))
                            Etiqueta('${t['numero']} · ${_num(aNum(t['litros']))} L', color: Marca.verde),
                        ]),
                      ],
                      if (r['prestados'] != null || aInt(r['devueltos']) > 0) ...[
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          if (r['prestados'] != null) ...[
                            Etiqueta('Propios ${aInt(r['turriles']) - aInt(r['prestados'])}', color: Marca.verde),
                            Etiqueta('Prestados ${aInt(r['prestados'])}', color: Marca.ambar),
                          ],
                          if (aInt(r['devueltos']) > 0) Etiqueta('Vacíos devueltos ${aInt(r['devueltos'])}', color: Marca.verdeVivo),
                        ]),
                      ],
                    ]),
                  ),
                ),
            ]),
    );
  }
}

// ─── Turriles prestados por el proveedor ───

class _Prestados extends StatefulWidget {
  const _Prestados({required this.version, required this.alCambiar});

  final int version;
  final VoidCallback alCambiar;

  @override
  State<_Prestados> createState() => _PrestadosState();
}

class _PrestadosState extends State<_Prestados> {
  final _vista = GlobalKey<VistaAsyncState<Map<String, dynamic>>>();

  @override
  void didUpdateWidget(_Prestados anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.version != widget.version) _vista.currentState?.recargar();
  }

  /// Devolución de vacíos fuera de una entrega, o saldo inicial / ajuste por conteo.
  Future<void> _movimiento(Map<String, dynamic> datos, {required bool devolucion, String proveedor = ''}) async {
    final prov = TextEditingController(text: proveedor);
    final cantidad = TextEditingController();
    final obs = TextEditingController();
    final fijo = proveedor.isNotEmpty;
    final conocidos = _proveedoresDe(datos);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) {
          final nombre = prov.text.trim();
          final actual = _debemosA(datos, nombre);
          final n = int.tryParse(cantidad.text);
          final valido = nombre.isNotEmpty &&
              n != null &&
              (devolucion ? n >= 1 && n <= actual : n != actual && obs.text.trim().length >= 3);
          return AlertDialog(
            title: Text(devolucion ? 'Devolver turriles vacíos' : 'Saldo inicial o ajuste'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(
                  controller: prov,
                  enabled: !fijo,
                  onChanged: (_) => setD(() {}),
                  decoration: InputDecoration(
                    labelText: 'Proveedor *',
                    helperText: nombre.isEmpty ? null : 'Hoy le debemos ${_plural(actual, 'turril', 'turriles')}',
                  ),
                ),
                if (!fijo && nombre.isEmpty) _SugerenciasProveedor(proveedores: conocidos, elegir: (p) => setD(() => prov.text = p)),
                const SizedBox(height: 12),
                TextField(
                  controller: cantidad,
                  autofocus: fijo,
                  onChanged: (_) => setD(() {}),
                  keyboardType: TextInputType.number,
                  inputFormatters: _soloDigitos,
                  decoration: InputDecoration(
                    labelText: devolucion ? 'Turriles vacíos que se lleva *' : 'Cuántos le debemos en realidad *',
                    helperText: devolucion
                        ? (n != null && n > actual ? 'Solo le debemos $actual' : null)
                        : (n != null && nombre.isNotEmpty ? 'Diferencia: ${n - actual > 0 ? '+' : ''}${n - actual}' : null),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: obs,
                  onChanged: (_) => setD(() {}),
                  decoration: InputDecoration(
                    labelText: devolucion ? 'Observación (opcional)' : 'Motivo *',
                    hintText: devolucion ? null : 'Ej.: saldo al iniciar el sistema, conteo físico',
                  ),
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
              FilledButton(onPressed: valido ? () => Navigator.pop(c, true) : null, child: const Text('Guardar')),
            ],
          );
        },
      ),
    );
    if (ok != true || !mounted) return;
    final n = int.parse(cantidad.text);
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/granel/prestamos', {
        'tipo': devolucion ? 'DEVOLUCION' : 'AJUSTE',
        'proveedor': prov.text.trim(),
        if (devolucion) 'cantidad': n else 'debemosReal': n,
        if (obs.text.trim().isNotEmpty) 'observacion': obs.text.trim(),
      }),
      exito: devolucion ? 'Devolución registrada' : 'Saldo actualizado',
    );
    if (r != null) widget.alCambiar();
  }

  @override
  Widget build(BuildContext context) {
    final gestiona = usuarioDe(context).puede('granel.gestionar');
    return VistaAsync<Map<String, dynamic>>(
      key: _vista,
      cargar: () async => ((await apiDe(context).get('/granel/prestamos')) as Map).cast<String, dynamic>(),
      builder: (context, datos, _) {
        final proveedores = (datos['proveedores'] as List? ?? const []).cast<Map<String, dynamic>>();
        final movimientos = (datos['movimientos'] as List? ?? const []).cast<Map<String, dynamic>>();
        return ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 88), children: [
          Bloque(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${aInt(datos['totalDebemos'])}',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Marca.verde)),
              const Text('turriles que le debemos a proveedores', style: TextStyle(color: Marca.tintaSuave)),
              const SizedBox(height: 6),
              const Text(
                'Turriles del proveedor que tenemos en planta. Los nuestros no se cuentan aquí: '
                'se los damos vacíos y vuelven llenos.',
                style: TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
              ),
            ]),
          ),
          Titulo(
            'Por proveedor',
            accion: gestiona
                ? TextButton.icon(
                    onPressed: () => _movimiento(datos, devolucion: false),
                    icon: const Icon(Icons.tune, size: 18),
                    label: const Text('Saldo inicial / ajuste'),
                  )
                : null,
          ),
          if (proveedores.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Aún no hay turriles prestados registrados.', style: TextStyle(color: Marca.tintaSuave)),
            ),
          for (final p in proveedores)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Bloque(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text('${p['proveedor']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    Etiqueta(
                      aInt(p['debemos']) == 0 ? 'Al día' : 'Le debemos ${aInt(p['debemos'])}',
                      color: aInt(p['debemos']) == 0 ? Marca.tintaSuave : Marca.ambar,
                    ),
                  ]),
                  if (gestiona)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
                        TextButton(
                          onPressed: () => _movimiento(datos, devolucion: false, proveedor: '${p['proveedor']}'),
                          child: const Text('Ajustar'),
                        ),
                        OutlinedButton(
                          onPressed: aInt(p['debemos']) > 0
                              ? () => _movimiento(datos, devolucion: true, proveedor: '${p['proveedor']}')
                              : null,
                          child: const Text('Devolver vacíos'),
                        ),
                      ]),
                    ),
                ]),
              ),
            ),
          const Titulo('Últimos movimientos'),
          if (movimientos.isEmpty) const Text('Sin movimientos.', style: TextStyle(color: Marca.tintaSuave)),
          for (final m in movimientos.take(50))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Bloque(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Etiqueta(
                          _tipoPrestamo[m['tipo']] ?? '${m['tipo']}',
                          color: switch (m['tipo']) {
                            'PRESTAMO' => Marca.ambar,
                            'DEVOLUCION' => Marca.verdeVivo,
                            _ => Marca.tintaSuave,
                          },
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('${m['proveedor']}',
                              style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                        ),
                      ]),
                      const SizedBox(height: 4),
                      Text(
                        [
                          fechaHora(m['fecha']),
                          if (m['usuario']?['nombre'] != null) m['usuario']['nombre'],
                          if ('${m['observacion'] ?? ''}'.isNotEmpty) m['observacion'],
                        ].join(' · '),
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
    );
  }
}
