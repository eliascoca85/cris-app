import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

/// Cambia cada vez que se confirma una salida: todos los avisos abiertos se recargan (estén en la pestaña que estén).
final salidasConfirmadas = ValueNotifier<int>(0);

/// Aviso para el almacén (o el encargado): hay producto que los vendedores sacaron solos y falta confirmar.
/// No muestra nada si no hay pendientes o el usuario no gestiona jornadas.
class AvisoPorConfirmar extends StatefulWidget {
  const AvisoPorConfirmar({super.key, this.alConfirmar, this.margen = const EdgeInsets.only(bottom: 16)});

  /// Se llama al volver de la pantalla de confirmación (para recargar la lista de quien lo muestra).
  final VoidCallback? alConfirmar;
  final EdgeInsets margen;

  @override
  State<AvisoPorConfirmar> createState() => _AvisoPorConfirmarState();
}

class _AvisoPorConfirmarState extends State<AvisoPorConfirmar> {
  Future<List<Map<String, dynamic>>>? _pendientes;

  @override
  void initState() {
    super.initState();
    salidasConfirmadas.addListener(_recargar);
  }

  @override
  void dispose() {
    salidasConfirmadas.removeListener(_recargar);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pendientes ??= _cargar();
  }

  void _recargar() {
    if (mounted) setState(() => _pendientes = _cargar());
  }

  Future<List<Map<String, dynamic>>> _cargar() async {
    if (!usuarioDe(context).puede('jornadas.gestionar')) return const [];
    final r = await apiDe(context).get('/jornadas/por-confirmar') as List;
    return r.cast<Map<String, dynamic>>();
  }

  Future<void> _abrir() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const PantallaPorConfirmar()));
    if (!mounted) return;
    _recargar();
    widget.alConfirmar?.call();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _pendientes,
      builder: (context, s) {
        final lista = s.data ?? const [];
        if (lista.isEmpty) return const SizedBox.shrink();
        final paquetes = lista.fold<int>(0, (a, j) => a + aInt(j['paquetes']));
        final n = lista.length;
        return Padding(
          padding: widget.margen,
          child: Material(
            color: Marca.oro.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _abrir,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  const Icon(Icons.fact_check_outlined, color: Marca.verde, size: 28),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Salidas por confirmar ($n)', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(
                        '$paquetes paq. que ${n == 1 ? 'un vendedor sacó' : 'sacaron los vendedores'} del almacén',
                        style: const TextStyle(color: Marca.tintaSuave, fontSize: 13),
                      ),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: Marca.verde),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Lista de jornadas con producto que sacó el vendedor y nadie confirmó todavía.
class PantallaPorConfirmar extends StatelessWidget {
  const PantallaPorConfirmar({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Salidas por confirmar')),
      body: VistaAsync<List<Map<String, dynamic>>>(
        cargar: () async => (await apiDe(context).get('/jornadas/por-confirmar') as List).cast<Map<String, dynamic>>(),
        builder: (context, lista, recargar) {
          if (lista.isEmpty) {
            return const Mensaje(icono: Icons.task_alt, texto: 'Todo confirmado.\nNo hay salidas pendientes.');
          }
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final j in lista)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Bloque(
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PantallaConfirmarCarga(jornadaId: j['id'] as String)),
                    );
                    recargar();
                  },
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text('${j['vehiculo']?['placa'] ?? '—'} · ${j['vendedor']?['nombre'] ?? '—'}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                      Etiqueta('${j['paquetes']} paq.', color: Marca.oro),
                    ]),
                    const SizedBox(height: 4),
                    Text(
                      [
                        dia(j['fecha']),
                        if (j['almacen'] != null) 'de ${j['almacen']['nombre']}',
                        if (j['estado'] != 'ABIERTA') '${j['estado']}'.toLowerCase(),
                      ].join(' · '),
                      style: const TextStyle(color: Marca.tintaSuave, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    for (final i in (j['items'] as List).cast<Map<String, dynamic>>())
                      Text('• ${i['producto']}: ${i['paquetes']} paq.', style: const TextStyle(fontSize: 13.5)),
                  ]),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

/// El almacén revisa lo que el vendedor dijo que sacó. Si coincide, confirma tal cual;
/// si no, ajusta la cantidad real de cada producto y la diferencia se corrige sola.
class PantallaConfirmarCarga extends StatefulWidget {
  const PantallaConfirmarCarga({super.key, required this.jornadaId});

  final String jornadaId;

  @override
  State<PantallaConfirmarCarga> createState() => _PantallaConfirmarCargaState();
}

class _PantallaConfirmarCargaState extends State<PantallaConfirmarCarga> {
  /// Cantidad real por producto; empieza con lo declarado por el vendedor.
  final _real = <String, int>{};
  final _declarado = <String, int>{};
  final _obs = TextEditingController();

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _cargar() async {
    final j = await apiDe(context).get('/jornadas/${widget.jornadaId}') as Map<String, dynamic>;
    final items = ((j['cargasPorConfirmar'] as Map?)?['items'] as List? ?? const []).cast<Map<String, dynamic>>();
    _declarado
      ..clear()
      ..addEntries(items.map((i) => MapEntry(i['productoId'] as String, aInt(i['paquetes']))));
    _real
      ..clear()
      ..addAll(_declarado);
    return j;
  }

  List<Map<String, dynamic>> get _correcciones => [
        for (final e in _real.entries)
          if (e.value != _declarado[e.key]) {'productoId': e.key, 'paquetes': e.value},
      ];

  Future<void> _confirmar() async {
    final correcciones = _correcciones;
    final ok = await ejecutar(
      context,
      () => apiDe(context).post('/jornadas/${widget.jornadaId}/confirmar', {
        'correcciones': correcciones,
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
      }),
      exito: correcciones.isEmpty ? 'Salida confirmada' : 'Salida corregida y confirmada',
    );
    if (ok == null) return;
    salidasConfirmadas.value++;
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final correcciones = _correcciones;
    return Scaffold(
      appBar: AppBar(title: const Text('Confirmar salida')),
      body: VistaAsync<Map<String, dynamic>>(
        cargar: _cargar,
        builder: (context, j, _) {
          final pendiente = (j['cargasPorConfirmar'] as Map?)?.cast<String, dynamic>() ?? const {};
          final items = (pendiente['items'] as List? ?? const []).cast<Map<String, dynamic>>();
          final abierta = j['estado'] == 'ABIERTA';
          if (items.isEmpty) {
            return const Mensaje(icono: Icons.task_alt, texto: 'Esta jornada no tiene salidas por confirmar.');
          }
          return ListView(padding: const EdgeInsets.all(12), children: [
            Bloque(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${j['vehiculo']?['placa'] ?? '—'}',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Marca.verde)),
                const SizedBox(height: 4),
                Text('${j['vendedor']?['nombre'] ?? '—'} · ${dia(j['fecha'])}', style: const TextStyle(color: Marca.tintaSuave)),
                if (j['almacen'] != null)
                  Text('Sacó de: ${j['almacen']['nombre']}', style: const TextStyle(color: Marca.tintaSuave, fontSize: 13)),
              ]),
            ),
            const SizedBox(height: 12),
            Text(
              abierta
                  ? 'Cuente lo que realmente salió. Si coincide con lo que dijo el vendedor, solo confirme.'
                  : 'La jornada ya no está abierta: solo se puede confirmar tal cual.',
              style: const TextStyle(color: Marca.tintaSuave, fontSize: 13.5),
            ),
            const Titulo('Lo que dijo que sacó'),
            for (final i in items) _filaProducto(i, abierta),
            const SizedBox(height: 12),
            TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
          ]);
        },
      ),
      bottomNavigationBar: BarraAccion(
        texto: correcciones.isEmpty ? 'Confirmar tal cual' : 'Corregir ${correcciones.length} y confirmar',
        icono: Icons.fact_check_outlined,
        onPressed: _declarado.isEmpty ? null : _confirmar,
      ),
    );
  }

  Widget _filaProducto(Map<String, dynamic> i, bool editable) {
    final id = i['productoId'] as String;
    final declarado = _declarado[id] ?? 0;
    final real = _real[id] ?? declarado;
    final dif = real - declarado;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloque(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${i['producto']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 2),
              Text(
                dif == 0 ? 'Dijo $declarado paq.' : 'Dijo $declarado · ${dif > 0 ? 'salieron $dif más' : 'salieron ${-dif} menos'}',
                style: TextStyle(fontSize: 12.5, color: dif == 0 ? Marca.tintaSuave : Marca.tomate, fontWeight: dif == 0 ? null : FontWeight.w700),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          if (editable)
            Contador(
              key: ValueKey(id),
              valor: real,
              onChanged: (v) => setState(() => _real[id] = v),
            )
          else
            Text('$declarado paq.', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
