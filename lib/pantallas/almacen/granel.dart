import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/dispositivo.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';
import '../ventas/ventas.dart' show verImagen;

const _estados = {'LLENO': 'Lleno', 'EN_USO': 'En uso', 'VACIO': 'Vacío', 'INACTIVO': 'Inactivo'};

// ─── Turriles y tanques ───

class PantallaGranel extends StatefulWidget {
  const PantallaGranel({super.key});

  @override
  State<PantallaGranel> createState() => _PantallaGranelState();
}

class _PantallaGranelState extends State<PantallaGranel> {
  final _vista = GlobalKey<VistaAsyncState<(Map<String, dynamic>, List<Map<String, dynamic>>)>>();
  String _filtro = 'DISPONIBLES';

  @override
  Widget build(BuildContext context) {
    final gestiona = usuarioDe(context).puede('granel.gestionar');
    const filtros = {'DISPONIBLES': 'Con aceite', 'VACIO': 'Vacíos', '': 'Todos'};
    return Scaffold(
      appBar: AppBar(title: const Text('Aceite a granel'), actions: [
        IconButton(
          tooltip: 'Recepciones',
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _Recepciones())),
          icon: const Icon(Icons.history),
        ),
      ]),
      floatingActionButton: gestiona
          ? FloatingActionButton.extended(
              onPressed: () async {
                final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const NuevaRecepcion()));
                if (ok == true) _vista.currentState?.recargar();
              },
              icon: const Icon(Icons.add),
              label: const Text('Recibir turriles'),
            )
          : null,
      body: VistaAsync<(Map<String, dynamic>, List<Map<String, dynamic>>)>(
        key: _vista,
        cargar: () async {
          final api = apiDe(context);
          final r = await Future.wait([api.get('/granel/resumen'), api.get('/granel', {'estado': _filtro})]);
          return ((r[0] as Map).cast<String, dynamic>(), (r[1] as List).cast<Map<String, dynamic>>());
        },
        builder: (context, datos, recargar) {
          final (resumen, depositos) = datos;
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
    final foto = d['fotoUrl'] as String?;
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
          if (foto != null)
            IconButton(tooltip: 'Ver foto', onPressed: () => verImagen(context, foto), icon: const Icon(Icons.image_outlined)),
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
  _FilaTurril({this.vence});

  final numero = TextEditingController();
  final litros = TextEditingController();
  DateTime? vence;
  File? foto;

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
  final _filas = [_FilaTurril()];
  DateTime _fecha = DateTime.now();
  bool _guardando = false;

  @override
  void dispose() {
    _proveedor.dispose();
    _obs.dispose();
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

  Future<void> _guardar() async {
    for (final (i, f) in _filas.indexed) {
      if (f.numero.text.trim().isEmpty || f.vence == null) {
        return avisar(context, 'Turril ${i + 1}: falta el número o la fecha de vencimiento', error: true);
      }
    }
    setState(() => _guardando = true);
    final api = apiDe(context);
    final turriles = <Map<String, dynamic>>[];
    for (final f in _filas) {
      String? url;
      if (f.foto != null) {
        url = await ejecutar(context, () => api.subirImagen(f.foto!, 'turril'));
        if (url == null) {
          if (mounted) setState(() => _guardando = false);
          return;
        }
      }
      final l = double.tryParse(f.litros.text.replaceAll(',', '.'));
      turriles.add({
        'numero': f.numero.text.trim(),
        'fechaVencimiento': diaApi(f.vence!),
        if (l != null && l > 0) 'litros': l,
        'fotoUrl': ?url,
      });
    }
    if (!mounted) return;
    final ok = await ejecutar(
      context,
      () => api.post('/granel/recepciones', {
        'proveedor': _proveedor.text.trim(),
        'fechaRecepcion': diaApi(_fecha),
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
        'turriles': turriles,
      }),
      exito: '${turriles.length} turriles recibidos',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recibir turriles')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
        TextField(controller: _proveedor, decoration: const InputDecoration(labelText: 'Proveedor')),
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
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final d = await _elegirDia(f.vence);
                        if (d != null) setState(() => f.vence = d);
                      },
                      icon: const Icon(Icons.event_busy_outlined, size: 18),
                      label: Text(f.vence == null ? 'Vencimiento *' : 'Vence ${dia(diaApi(f.vence!))}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (f.foto != null)
                    Stack(children: [
                      ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(f.foto!, width: 48, height: 48, fit: BoxFit.cover)),
                      Positioned.fill(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(onTap: () => setState(() => f.foto = null)),
                        ),
                      ),
                    ])
                  else
                    IconButton.outlined(
                      tooltip: 'Foto',
                      onPressed: () async {
                        final foto = await elegirFoto(context);
                        if (foto != null) setState(() => f.foto = foto);
                      },
                      icon: const Icon(Icons.photo_camera_outlined),
                    ),
                ]),
              ]),
            ),
          ),
        if (_filas.length < 200)
          OutlinedButton.icon(
            onPressed: () => setState(() => _filas.add(_FilaTurril(vence: _filas.last.vence))),
            icon: const Icon(Icons.add),
            label: const Text('Agregar turril'),
          ),
        const SizedBox(height: 12),
        TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
        const SizedBox(height: 6),
        const Text('Si deja los litros vacíos se toma el turril lleno. Toque la foto para quitarla.',
            style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave)),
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
                      child: Row(children: [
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
                    ),
                  ),
              ]),
      ),
    );
  }
}
