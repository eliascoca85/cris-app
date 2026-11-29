import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../tema.dart';
import '../../util/dispositivo.dart';
import '../../util/formato.dart';
import '../../widgets/cantidades.dart';
import '../../widgets/comunes.dart';
import 'cobro.dart';
import 'dictado_voz.dart';
import 'nota_venta.dart';

/// Lista de ventas (el vendedor ve solo las suyas) con filtro por día (hoy por defecto) y por estado.
class PestanaVentas extends StatefulWidget {
  const PestanaVentas({super.key});

  @override
  State<PestanaVentas> createState() => _PestanaVentasState();
}

class _PestanaVentasState extends State<PestanaVentas> {
  static const _filtros = {'': 'Todas', 'PENDIENTE': 'Pendientes', 'PARCIAL': 'Parciales', 'COBRADA': 'Cobradas', 'RETIRADA': 'Retiradas'};

  final _ventas = <Map<String, dynamic>>[];
  String _estado = '';
  bool _soloHoy = true;
  int _pagina = 0;
  int _paginas = 1;
  num _totalMonto = 0;
  bool _cargando = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _recargar();
  }

  Future<void> _recargar() async {
    _pagina = 0;
    _paginas = 1;
    await _mas(reiniciar: true);
  }

  Future<void> _mas({bool reiniciar = false}) async {
    if (_cargando) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final r = await apiDe(context).get('/ventas', {
        'estado': _estado,
        if (_soloHoy) 'desde': diaApi(DateTime.now()),
        if (_soloHoy) 'hasta': diaApi(DateTime.now()),
        'pagina': _pagina + 1,
        'porPagina': 30,
      }) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        if (reiniciar) _ventas.clear();
        _ventas.addAll((r['datos'] as List).cast<Map<String, dynamic>>());
        _pagina = aInt(r['pagina']);
        _paginas = aInt(r['paginas']);
        _totalMonto = aNum(r['totalMonto']);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _abrir(Map<String, dynamic> v) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => DetalleVenta(id: v['id'] as String)));
    _recargar();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 72 + (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0, 42),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  label: const Text('Solo hoy'),
                  selected: _soloHoy,
                  onSelected: (v) {
                    setState(() => _soloHoy = v);
                    _recargar();
                  },
                ),
              ),
              const VerticalDivider(width: 12, indent: 6, endIndent: 6),
              for (final f in _filtros.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(f.value),
                    selected: _estado == f.key,
                    onSelected: (_) {
                      setState(() => _estado = f.key);
                      _recargar();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: _cuerpo()),
      ],
    );
  }

  Widget _cuerpo() {
    if (_ventas.isEmpty && _cargando) return const Center(child: CircularProgressIndicator());
    if (_ventas.isEmpty && _error != null) {
      return Mensaje(
        icono: Icons.cloud_off_outlined,
        texto: textoError(_error!),
        accion: OutlinedButton.icon(onPressed: _recargar, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
      );
    }
    return RefreshIndicator(
      onRefresh: _recargar,
      child: _ventas.isEmpty
          ? Mensaje(icono: Icons.receipt_long_outlined, texto: _soloHoy ? 'No hay ventas hoy.' : 'No hay ventas.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 20),
                  child: Indicador(
                    etiqueta: 'Total de ventas',
                    valor: bs(_totalMonto),
                    icono: Icons.receipt_long_outlined,
                  ),
                ),
                for (final v in _ventas) TarjetaVenta(venta: v, conVendedor: true, onTap: () => _abrir(v)),
                if (_pagina < _paginas)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Center(
                      child: _cargando
                          ? const CircularProgressIndicator()
                          : OutlinedButton(onPressed: _mas, child: const Text('Cargar más')),
                    ),
                  ),
              ],
            ),
    );
  }
}

class TarjetaVenta extends StatelessWidget {
  const TarjetaVenta({super.key, required this.venta, this.onTap, this.conVendedor = false});

  final Map<String, dynamic> venta;
  final VoidCallback? onTap;
  final bool conVendedor;

  @override
  Widget build(BuildContext context) {
    final v = venta;
    final estado = '${v['estado']}';
    final sub = [
      fechaHora(v['fecha']),
      if (conVendedor && v['vendedor'] != null) '${v['vendedor']['nombre']}',
      if (v['jornada']?['vehiculo']?['placa'] != null)
        '${v['jornada']['vehiculo']['placa']}'
      else if (v['almacen'] != null)
        '${v['almacen']['nombre']}',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloque(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'N° ${v['numero']} · ${v['cliente']?['nombre'] ?? 'Sin cliente'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(sub.join(' · '), style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(bs(v['total']), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Etiqueta(estadosVenta[estado] ?? estado, color: Etiqueta.deEstado(estado)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DatosVenta {
  _DatosVenta(this.opciones, this.precios);

  final List<OpcionProducto> opciones;
  final Map<String, double> precios;
}

/// Venta desde el vehículo: productos del stock de la jornada, cliente opcional, GPS y cobro inmediato opcional.
class NuevaVenta extends StatefulWidget {
  const NuevaVenta({super.key, required this.jornadaId, this.abrirVozDirecto = false});

  final bool abrirVozDirecto;

  final String jornadaId;

  @override
  State<NuevaVenta> createState() => _NuevaVentaState();
}

class _NuevaVentaState extends State<NuevaVenta> {
  final _cantidades = <String, int>{};
  final _cobro = DatosCobro();
  final _obs = TextEditingController();
  final _nombre = TextEditingController();
  Map<String, double> _precios = const {};
  Map<String, dynamic>? _cliente;
  Position? _posicion;
  bool _buscandoGps = true;
  bool _cobrar = true;

  double get _total => _cantidades.entries.fold(0, (a, e) => a + e.value * (_precios[e.key] ?? 0));

  @override
  void initState() {
    super.initState();
    if (widget.abrirVozDirecto) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _dictarVoz());
    }
    ubicacionActual().then((p) {
      if (mounted) {
        setState(() {
          _posicion = p;
          _buscandoGps = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _cobro.dispose();
    _obs.dispose();
    _nombre.dispose();
    super.dispose();
  }

  Future<_DatosVenta> _cargar() async {
    final api = apiDe(context);
    final r = await Future.wait([
      api.get('/jornadas/${widget.jornadaId}/stock'),
      api.get('/productos', {'activo': true}),
    ]);
    final precios = <String, double>{
      for (final p in (r[1] as List).cast<Map<String, dynamic>>())
        if (p['precioPaquete'] != null) p['id'] as String: aNum(p['precioPaquete']),
    };
    _precios = precios;
    final opciones = [
      for (final s in (r[0] as List).cast<Map<String, dynamic>>())
        if (_vendibles(s) > 0)
          OpcionProducto(
            id: s['productoId'] as String,
            nombre: '${s['producto']}',
            disponible: _vendibles(s),
            detalle: precios[s['productoId']] == null ? 'sin precio' : '${bs(precios[s['productoId']])} c/u',
          ),
    ];
    return _DatosVenta(opciones, precios);
  }

  void _cambioCantidades() {
    setState(() => _cobro.monto.text = _total.toStringAsFixed(2));
  }

  Future<void> _dictarVoz() async {
    final res = await HojaDictadoVoz.mostrar(context, jornadaId: widget.jornadaId);
    if (res == null || !mounted) return;

    setState(() {
      _cantidades.clear();
      for (final item in res.items) {
        if (item.paquetes > 0) {
          _cantidades[item.productoId] = item.paquetes;
        }
      }
      if (res.cliente != null) {
        _cliente = res.cliente;
        _nombre.clear();
      } else if (res.clienteDicho != null && res.clienteDicho!.isNotEmpty) {
        _cliente = null;
        _nombre.text = res.clienteDicho!;
      }
      if (res.cobro.cobrar != null) {
        _cobrar = res.cobro.cobrar!;
      }
      if (_cobrar) {
        _cobro.metodo = res.cobro.metodo;
        _cobro.monto.text = res.cobro.monto > 0
            ? res.cobro.monto.toStringAsFixed(2)
            : _total.toStringAsFixed(2);
        if (res.cobro.titular != null && res.cobro.titular!.isNotEmpty) {
          _cobro.titular.text = res.cobro.titular!;
        }
      } else {
        _cobro.monto.text = _total.toStringAsFixed(2);
      }
      if (res.observacion != null && res.observacion!.isNotEmpty) {
        _obs.text = res.observacion!;
      }
    });

    if (mounted) {
      avisar(context, 'Venta cargada por voz. Verifique y confirme.');
    }
  }


  Future<void> _guardar() async {
    final items = itemsDe(_cantidades);
    if (items.isEmpty) return avisar(context, 'Agregue al menos un producto', error: true);
    Map<String, dynamic>? cobro;
    if (_cobrar) {
      cobro = _cobro.armar(context, maximo: _total);
      if (cobro == null) return;
    }
    if (!mounted) return;
    final nombre = _nombre.text.trim();
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/ventas', {
        'jornadaId': widget.jornadaId,
        if (_cliente != null) 'clienteId': _cliente!['id'] else if (nombre.isNotEmpty) 'clienteNombre': nombre,
        'items': items,
        if (_posicion != null) 'latitud': _posicion!.latitude,
        if (_posicion != null) 'longitud': _posicion!.longitude,
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
        'cobro': ?cobro,
      }),
      exito: 'Venta registrada',
    );
    if (r is! Map || !mounted) return;
    final id = r['id'] as String;
    if (r['estado'] == 'COBRADA') await preguntarCerrarVenta(context, id);
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DetalleVenta(id: id)));
  }

  @override
  Widget build(BuildContext context) {
    final total = _total;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nueva venta'),
        actions: [
          IconButton(
            onPressed: _dictarVoz,
            icon: const Icon(Icons.mic, color: Marca.oro),
            tooltip: 'Dictar venta con IA (Voz)',
          ),
        ],
      ),
      body: VistaAsync<_DatosVenta>(
        cargar: _cargar,
        builder: (context, d, _) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FilledButton.tonalIcon(
                onPressed: _dictarVoz,
                icon: const Icon(Icons.auto_awesome, color: Marca.verde),
                label: Text(
                  _cantidades.isEmpty
                      ? 'Dictar venta rápida con IA (Voz)'
                      : 'Volver a dictar con IA',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: Marca.verdeSuave,
                  foregroundColor: Marca.verde,
                ),
              ),
            ),
            CampoCliente(nombre: _nombre, cliente: _cliente, onElegido: (c) => setState(() => _cliente = c)),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
              child: Row(
                children: [
                  Icon(_posicion != null ? Icons.location_on : Icons.location_off_outlined, size: 16, color: Marca.tintaSuave),
                  const SizedBox(width: 4),
                  Text(
                    _buscandoGps
                        ? 'Buscando ubicación…'
                        : _posicion != null
                        ? 'Ubicación registrada'
                        : 'Sin ubicación (la venta se guarda igual)',
                    style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
                  ),
                ],
              ),
            ),
            const Titulo('Productos'),
            if (d.opciones.isEmpty)
              const Bloque(
                child: Text('El vehículo no tiene producto para vender.', style: TextStyle(color: Marca.tintaSuave)),
              )
            else
              ListaCantidades(opciones: d.opciones, cantidades: _cantidades, onChanged: _cambioCantidades),
            const SizedBox(height: 8),
            Bloque(child: Dato('Total', bs(total), fuerte: true)),
            const SizedBox(height: 8),
            SwitchListTile(
              value: _cobrar,
              onChanged: (v) => setState(() => _cobrar = v),
              title: const Text('Cobrar ahora'),
              subtitle: const Text('Si no, cobre desde el detalle antes del cierre'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            if (_cobrar) FormCobro(datos: _cobro, onChanged: () => setState(() {})),
            const SizedBox(height: 12),
            TextField(
              controller: _obs,
              decoration: const InputDecoration(labelText: 'Observación (opcional)'),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BarraAccion(
        texto: total > 0 ? 'Registrar venta · ${bs(total)}' : 'Registrar venta',
        icono: Icons.check,
        onPressed: _cantidades.isEmpty ? null : _guardar,
      ),
    );
  }
}

/// Cliente de la venta en un solo campo: mientras se escribe aparecen los clientes registrados que coinciden;
/// tocar uno lo elige. Si no se elige ninguno, se envía el nombre escrito y el servidor usa el cliente con ese
/// nombre exacto o lo registra.
class CampoCliente extends StatefulWidget {
  const CampoCliente({super.key, required this.nombre, required this.cliente, required this.onElegido});

  final TextEditingController nombre;
  final Map<String, dynamic>? cliente;
  final ValueChanged<Map<String, dynamic>?> onElegido;

  @override
  State<CampoCliente> createState() => _CampoClienteState();
}

class _CampoClienteState extends State<CampoCliente> {
  Timer? _espera;
  int _consulta = 0;
  bool _buscando = false;
  List<Map<String, dynamic>> _sugerencias = const [];

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  void _cambio(String texto) {
    _espera?.cancel();
    final q = texto.trim();
    if (q.length < 2) {
      setState(() {
        _sugerencias = const [];
        _buscando = false;
      });
      return;
    }
    setState(() => _buscando = true);
    _espera = Timer(const Duration(milliseconds: 350), () => _buscar(q));
  }

  Future<void> _buscar(String q) async {
    final n = ++_consulta;
    try {
      final r = await apiDe(context).get('/clientes', {'q': q, 'activo': true, 'porPagina': 6}) as Map<String, dynamic>;
      // Solo vale la respuesta de la última búsqueda
      if (!mounted || n != _consulta) return;
      setState(() => _sugerencias = (r['datos'] as List).cast<Map<String, dynamic>>());
    } catch (_) {
      if (mounted && n == _consulta) setState(() => _sugerencias = const []);
    } finally {
      if (mounted && n == _consulta) setState(() => _buscando = false);
    }
  }

  void _elegir(Map<String, dynamic>? c) {
    FocusScope.of(context).unfocus();
    widget.nombre.clear();
    setState(() => _sugerencias = const []);
    widget.onElegido(c);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cliente;
    if (c != null) {
      return Bloque(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            const Icon(Icons.storefront_outlined, color: Marca.verde),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${c['nombre']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (c['codigo'] != null || c['direccion'] != null) Text([if (c['codigo'] != null) '${c['codigo']}', if (c['direccion'] != null) '${c['direccion']}'].join(' · '), style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave)),
                ],
              ),
            ),
            IconButton(tooltip: 'Cambiar cliente', onPressed: () => _elegir(null), icon: const Icon(Icons.close)),
          ],
        ),
      );
    }

    final texto = widget.nombre.text.trim();
    final exacto = _sugerencias.any((s) => '${s['nombre']}'.toLowerCase() == texto.toLowerCase());
    final ayuda = texto.length < 2
        ? 'Escriba para buscar; si no está registrado, se agrega'
        : _buscando
        ? 'Buscando…'
        : exacto
        ? 'Ya está registrado: tóquelo para elegirlo'
        : 'Cliente nuevo: se registrará «$texto»';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: widget.nombre,
          maxLength: 120,
          textCapitalization: TextCapitalization.words,
          onChanged: _cambio,
          decoration: InputDecoration(
            labelText: 'Cliente (opcional)',
            helperText: ayuda,
            prefixIcon: const Icon(Icons.storefront_outlined),
            suffixIcon: _buscando
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : null,
            counterText: '',
          ),
        ),
        if (_sugerencias.isNotEmpty && texto.length >= 2)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Bloque(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final s in _sugerencias)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.person_outline, color: Marca.verde),
                      title: Text('${s['nombre']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: (s['codigo'] != null || s['direccion'] != null) ? Text([if (s['codigo'] != null) '${s['codigo']}', if (s['direccion'] != null) '${s['direccion']}'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis) : null,
                      onTap: () => _elegir(s),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Detalle de una venta: productos, cobros y acciones (cobrar, retirar) mientras su jornada está abierta.
class DetalleVenta extends StatelessWidget {
  const DetalleVenta({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final u = usuarioDe(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Venta')),
      body: VistaAsync<Map<String, dynamic>>(
        cargar: () async => await apiDe(context).get('/ventas/$id') as Map<String, dynamic>,
        builder: (context, v, recargar) {
          final estado = '${v['estado']}';
          final items = (v['items'] as List? ?? const []).cast<Map<String, dynamic>>();
          final cobros = (v['cobros'] as List? ?? const []).cast<Map<String, dynamic>>();
          final saldo = aNum(v['saldo']);
          final jornadaAbierta = v['jornada'] == null || v['jornada']['estado'] == 'ABIERTA';
          final propia = v['vendedorId'] == u.id || u.puede('operaciones.a_nombre_de');
          final operable = jornadaAbierta && propia && u.puede('ventas.crear');
          final pendiente = estado == 'PENDIENTE' || estado == 'PARCIAL';
          // Se puede retirar aunque ya esté pagada: lo pagado de más se devuelve al cliente
          final retirable =
              estado != 'ANULADA' && v['cerradaEn'] == null && items.any((i) => aInt(i['paquetes']) > aInt(i['paquetesRetirados']));
          // Abierta: se pueden agregar o quitar productos aunque ya esté cobrada (hasta cerrarla o cerrar la jornada)
          final editable = operable && v['editable'] == true;
          final cerrable = editable && (estado == 'COBRADA' || estado == 'RETIRADA');

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
            children: [
              Bloque(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Venta N° ${v['numero']}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Marca.verde),
                          ),
                        ),
                        Etiqueta(estadosVenta[estado] ?? estado, color: Etiqueta.deEstado(estado)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(v['cliente']?['nombre'] as String? ?? 'Sin cliente', style: const TextStyle(fontSize: 15)),
                    Text(
                      [
                        fechaHora(v['fecha']),
                        if (v['jornada']?['vehiculo']?['placa'] != null) '${v['jornada']['vehiculo']['placa']}',
                      ].join(' · '),
                      style: const TextStyle(color: Marca.tintaSuave, fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (estado != 'ANULADA') ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    if (await abrirNotaVenta(context, v)) recargar();
                  },
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Emitir nota de venta'),
                ),
              ],
              if (operable && (pendiente || retirable)) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (pendiente)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            if (!await cobrarVenta(context, ventaId: id, saldo: saldo) || !context.mounted) return;
                            await _trasCobrar(context, id);
                            recargar();
                          },
                          icon: const Icon(Icons.payments_outlined),
                          label: const Text('Cobrar'),
                        ),
                      ),
                    if (pendiente && retirable) const SizedBox(width: 8),
                    if (retirable)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            if (await _retirar(
                              context,
                              id,
                              items,
                              cobrado: aNum(v['cobrado']).toDouble(),
                              total: aNum(v['total']).toDouble(),
                            )) {
                              recargar();
                            }
                          },
                          icon: const Icon(Icons.undo),
                          label: const Text('Retirar'),
                        ),
                      ),
                  ],
                ),
              ],
              if (editable) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final r = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => EditarVenta(venta: v)));
                          if (r == true) recargar();
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Editar productos'),
                      ),
                    ),
                    if (cerrable) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () async {
                            if (await preguntarCerrarVenta(context, id, cobrada: false)) recargar();
                          },
                          icon: const Icon(Icons.lock_outline),
                          label: const Text('Cerrar venta'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              if (v['cerradaEn'] != null)
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Row(
                    children: [
                      Icon(Icons.lock_outline, size: 16, color: Marca.tintaSuave),
                      SizedBox(width: 6),
                      Text('Venta cerrada: ya no se editan sus productos.', style: TextStyle(color: Marca.tintaSuave, fontSize: 13)),
                    ],
                  ),
                ),
              const Titulo('Productos'),
              Bloque(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  children: [
                    for (final i in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${i['producto']?['nombre']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                  Text(
                                    [
                                      '${i['paquetes']} × ${bs(i['precioPaquete'])}',
                                      if (i['lote']?['codigo'] != null) 'Lote ${i['lote']['codigo']}',
                                      if (aInt(i['paquetesRetirados']) > 0) '${i['paquetesRetirados']} retirados',
                                    ].join(' · '),
                                    style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
                                  ),
                                ],
                              ),
                            ),
                            Text(bs(aNum(i['precioPaquete']) * (aInt(i['paquetes']) - aInt(i['paquetesRetirados'])))),
                          ],
                        ),
                      ),
                    const Divider(),
                    Dato('Total', bs(v['total']), fuerte: true),
                    Dato('Cobrado', bs(v['cobrado'])),
                    if (saldo > 0) Dato('Saldo', bs(saldo), color: Marca.tomate, fuerte: true),
                  ],
                ),
              ),
              if (cobros.isNotEmpty) ...[
                const Titulo('Cobros'),
                for (final c in cobros)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Bloque(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(
                        children: [
                          Icon(c['metodo'] == 'QR' ? Icons.qr_code_2 : Icons.payments_outlined, color: Marca.verde),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(bs(c['monto']), style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(
                                  '${c['metodo'] == 'QR' ? 'QR' : 'Efectivo'} · ${fechaHora(c['fecha'])}',
                                  style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
                                ),
                                if ('${c['titularPago'] ?? ''}'.isNotEmpty)
                                  Text('Titular: ${c['titularPago']}', style: const TextStyle(fontSize: 12.5)),
                              ],
                            ),
                          ),
                          if (c['comprobanteUrl'] != null)
                            IconButton(
                              tooltip: 'Ver comprobante',
                              onPressed: () => verImagen(context, c['comprobanteUrl'] as String),
                              icon: const Icon(Icons.image_outlined),
                            ),
                          Etiqueta(estadosCobro['${c['estado']}'] ?? '${c['estado']}', color: Etiqueta.deEstado('${c['estado']}')),
                        ],
                      ),
                    ),
                  ),
              ],
              if (!jornadaAbierta)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('La jornada de esta venta ya está cerrada.', style: TextStyle(color: Marca.tintaSuave)),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Pregunta si se cierra la venta (ya no se edita) o se deja abierta por si el cliente agrega o devuelve producto.
/// Al cerrar la jornada las ventas quedan cerradas solas. Devuelve true si se cerró.
Future<bool> preguntarCerrarVenta(BuildContext context, String ventaId, {bool cobrada = true}) async {
  final cerrar = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: Icon(cobrada ? Icons.task_alt : Icons.lock_outline, color: Marca.verde),
      title: Text(cobrada ? 'Venta cobrada' : 'Cerrar venta'),
      content: const Text(
        '¿Cerrar la venta? Ya no podrá agregar ni quitar productos.\n\n'
        'Si la deja abierta podrá editarla hasta que cierre su jornada.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Dejar abierta')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cerrar venta')),
      ],
    ),
  );
  if (cerrar != true || !context.mounted) return false;
  final r = await ejecutar(context, () => apiDe(context).post('/ventas/$ventaId/cerrar'), exito: 'Venta cerrada');
  return r != null;
}

/// Después de un cobro: si la venta quedó pagada, ofrece cerrarla.
Future<void> _trasCobrar(BuildContext context, String ventaId) async {
  try {
    final v = await apiDe(context).get('/ventas/$ventaId') as Map<String, dynamic>;
    if (v['estado'] == 'COBRADA' && v['editable'] == true && context.mounted) await preguntarCerrarVenta(context, ventaId);
  } catch (_) {
    // Sin conexión: la venta queda abierta y se puede cerrar desde el detalle
  }
}

class _DatosEdicion {
  _DatosEdicion(this.opciones, this.precios);

  final List<OpcionProducto> opciones;
  final Map<String, double> precios;
}

/// Agregar o quitar productos de una venta abierta, aunque ya esté cobrada. Lo agregado sale del vehículo;
/// lo quitado vuelve a él. Si el total baja de lo cobrado, la diferencia se devuelve al cliente.
class EditarVenta extends StatefulWidget {
  const EditarVenta({super.key, required this.venta});

  final Map<String, dynamic> venta;

  @override
  State<EditarVenta> createState() => _EditarVentaState();
}

class _EditarVentaState extends State<EditarVenta> {
  /// Paquetes vigentes (vendidos − retirados) por producto, antes de editar.
  final _actual = <String, int>{};

  /// Precio de lo que ya está en la venta (al quitar se devuelve a ese precio).
  final _precioVendido = <String, double>{};
  final _cantidades = <String, int>{};
  Map<String, double> _precios = const {};

  String get _id => widget.venta['id'] as String;
  double get _cobrado => aNum(widget.venta['cobrado']).toDouble();
  double get _totalActual => aNum(widget.venta['total']).toDouble();

  @override
  void initState() {
    super.initState();
    for (final i in (widget.venta['items'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final n = aInt(i['paquetes']) - aInt(i['paquetesRetirados']);
      if (n <= 0) continue;
      final p = i['productoId'] as String;
      _actual[p] = (_actual[p] ?? 0) + n;
      _precioVendido[p] = aNum(i['precioPaquete']).toDouble();
    }
    _cantidades.addAll(_actual);
  }

  Future<_DatosEdicion> _cargar() async {
    final api = apiDe(context);
    final jornadaId = (widget.venta['jornadaId'] ?? widget.venta['jornada']?['id']) as String;
    final r = await Future.wait([
      api.get('/jornadas/$jornadaId/stock'),
      api.get('/productos', {'activo': true}),
    ]);
    final productos = (r[1] as List).cast<Map<String, dynamic>>();
    final precios = <String, double>{
      for (final p in productos)
        if (p['precioPaquete'] != null) p['id'] as String: aNum(p['precioPaquete']).toDouble(),
    };
    _precios = precios;
    final enVehiculo = {for (final s in (r[0] as List).cast<Map<String, dynamic>>()) s['productoId'] as String: _vendibles(s)};
    final nombres = {
      for (final p in productos) p['id'] as String: '${p['nombre']}',
      for (final i in (widget.venta['items'] as List? ?? const []).cast<Map<String, dynamic>>())
        i['productoId'] as String: '${i['producto']?['nombre']}',
      for (final s in (r[0] as List).cast<Map<String, dynamic>>()) s['productoId'] as String: '${s['producto']}',
    };
    // Lo que ya está en la venta primero; luego lo que queda en el vehículo
    final ids = [
      ..._actual.keys,
      for (final e in enVehiculo.entries)
        if (e.value > 0 && !_actual.containsKey(e.key)) e.key,
    ];
    final opciones = [
      for (final id in ids)
        OpcionProducto(
          id: id,
          nombre: nombres[id] ?? 'Producto',
          disponible: (_actual[id] ?? 0) + (enVehiculo[id] ?? 0),
          detalle: [
            if ((_actual[id] ?? 0) > 0) 'En la venta: ${_actual[id]}',
            if (precios[id] != null) '${bs(precios[id])} c/u' else if (_precioVendido[id] == null) 'sin precio',
          ].join(' · '),
        ),
    ];
    return _DatosEdicion(opciones, precios);
  }

  /// Nuevo total estimado: lo agregado al precio vigente, lo quitado al precio en que se vendió.
  double get _nuevoTotal {
    var t = _totalActual;
    for (final id in {..._actual.keys, ..._cantidades.keys}) {
      final d = (_cantidades[id] ?? 0) - (_actual[id] ?? 0);
      if (d > 0) t += d * (_precios[id] ?? 0);
      if (d < 0) t += d * (_precioVendido[id] ?? 0);
    }
    return t;
  }

  bool get _hayCambios => {..._actual.keys, ..._cantidades.keys}.any((id) => (_cantidades[id] ?? 0) != (_actual[id] ?? 0));

  Future<void> _guardar() async {
    if (_cantidades.values.every((n) => n == 0)) {
      return avisar(context, 'La venta debe quedar con al menos un producto; para quitarlo todo, anúlela', error: true);
    }
    final nuevo = _nuevoTotal;
    final diferencia = nuevo - _cobrado;
    final ok = await confirmar(
      context,
      'Guardar cambios',
      [
        'Nuevo total: ${bs(nuevo)} (antes ${bs(_totalActual)}).',
        if (diferencia > 0.004 && _cobrado > 0) 'Falta cobrar ${bs(diferencia)}.',
        if (diferencia < -0.004) 'Devuelva ${bs(-diferencia)} en efectivo al cliente.',
      ].join('\n\n'),
      si: 'Guardar',
    );
    if (!ok || !mounted) return;
    final r = await ejecutar(
      context,
      () => apiDe(context).patch('/ventas/$_id', {
        'items': [
          for (final id in {..._actual.keys, ..._cantidades.keys})
            if ((_cantidades[id] ?? 0) != (_actual[id] ?? 0)) {'productoId': id, 'paquetes': _cantidades[id] ?? 0},
        ],
      }),
      exito: 'Venta actualizada',
    );
    if (r is! Map || !mounted) return;
    await _avisarDevolucion(context, r['devuelto']);
    if (!mounted) return;
    final saldo = aNum(r['saldo']).toDouble();
    if (saldo > 0 && mounted && await cobrarVenta(context, ventaId: _id, saldo: saldo) && mounted) {
      await _trasCobrar(context, _id);
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final nuevo = _nuevoTotal;
    final diferencia = nuevo - _cobrado;
    return Scaffold(
      appBar: AppBar(title: Text('Editar venta N° ${widget.venta['numero']}')),
      body: VistaAsync<_DatosEdicion>(
        cargar: _cargar,
        builder: (context, d, _) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            const Text(
              'Ajuste las cantidades. Lo que agregue sale del vehículo y lo que quite vuelve a él.',
              style: TextStyle(color: Marca.tintaSuave),
            ),
            const Titulo('Productos'),
            ListaCantidades(opciones: d.opciones, cantidades: _cantidades, onChanged: () => setState(() {})),
            const SizedBox(height: 8),
            Bloque(
              child: Column(
                children: [
                  Dato('Total anterior', bs(_totalActual)),
                  Dato('Nuevo total', bs(nuevo), fuerte: true),
                  Dato('Cobrado', bs(_cobrado)),
                  if (diferencia > 0.004 && _cobrado > 0) Dato('Falta cobrar', bs(diferencia), color: Marca.tomate, fuerte: true),
                  if (diferencia < -0.004) Dato('Devolver al cliente', bs(-diferencia), color: Marca.tomate, fuerte: true),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BarraAccion(texto: 'Guardar cambios', icono: Icons.check, onPressed: _hayCambios ? _guardar : null),
    );
  }
}

void verImagen(BuildContext context, String url) {
  showDialog<void>(
    context: context,
    builder: (c) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: InteractiveViewer(
        child: Image.network(
          url,
          errorBuilder: (_, _, _) => const Padding(padding: EdgeInsets.all(24), child: Text('No se pudo cargar la imagen.')),
        ),
      ),
    ),
  );
}

/// Aviso de lo que hay que devolver al cliente (el servidor ya ajustó el cobro o lo marcó como devuelto).
Future<void> _avisarDevolucion(BuildContext context, Object? monto) async {
  final devuelto = aNum(monto);
  if (devuelto <= 0 || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.payments_outlined, color: Marca.verde),
      title: const Text('Devolver al cliente'),
      content: Text('Devuelva ${bs(devuelto)} al cliente como acuerden (efectivo o QR). '
          'La venta ya quedó marcada como devuelta.'),
      actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Listo'))],
    ),
  );
}

/// Retiro de producto (el cliente no pagó o lo devuelve, aunque ya haya pagado): por ítem o todo. Vuelve al vehículo.
Future<bool> _retirar(
  BuildContext context,
  String ventaId,
  List<Map<String, dynamic>> items, {
  double cobrado = 0,
  double total = 0,
}) async {
  final pendientes = [
    for (final i in items)
      if (aInt(i['paquetes']) > aInt(i['paquetesRetirados'])) i,
  ];
  final cantidades = {for (final i in pendientes) i['id'] as String: aInt(i['paquetes']) - aInt(i['paquetesRetirados'])};
  final precio = {for (final i in pendientes) i['id'] as String: aNum(i['precioPaquete']).toDouble()};
  final motivo = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final monto = cantidades.entries.fold<double>(0, (s, e) => s + e.value * precio[e.key]!);
        final devolver = cobrado - (total - monto);
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(c).bottom + 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Retirar producto', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const Text('El producto vuelve al vehículo y la venta baja su total.', style: TextStyle(color: Marca.tintaSuave)),
                if (devolver > 0.004)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Ya pagó: devuelva ${bs(devolver)} en efectivo al cliente (aunque haya pagado por QR).',
                      style: const TextStyle(color: Marca.tomate, fontWeight: FontWeight.w600),
                    ),
                  ),
                const SizedBox(height: 12),
                for (final i in pendientes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text('${i['producto']?['nombre']}')),
                        Contador(
                          valor: cantidades[i['id']]!,
                          max: aInt(i['paquetes']) - aInt(i['paquetesRetirados']),
                          onChanged: (v) => set(() => cantidades[i['id'] as String] = v),
                        ),
                      ],
                    ),
                  ),
                TextField(
                  controller: motivo,
                  decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: cantidades.values.every((v) => v == 0) ? null : () => Navigator.pop(c, true),
                  child: const Text('Retirar'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (ok != true || !context.mounted) return false;
  final texto = motivo.text.trim();
  final r = await ejecutar(
    context,
    () => apiDe(context).post('/ventas/$ventaId/retiros', {
      'items': [
        for (final e in cantidades.entries)
          if (e.value > 0) {'ventaItemId': e.key, 'paquetes': e.value},
      ],
      if (texto.isNotEmpty) 'motivo': texto,
    }),
    exito: 'Producto retirado',
  );
  if (r is! Map || !context.mounted) return false;
  await _avisarDevolucion(context, r['devuelto']);
  return true;
}

/// Paquetes que se pueden vender del vehículo: sin los vencidos (servidores antiguos solo mandan `paquetes`).
int _vendibles(Map<String, dynamic> s) => aInt(s['vendibles'] ?? s['paquetes']);
