import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/dispositivo.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';
import '../ventas/ventas.dart';

Future<List<Map<String, dynamic>>> _buscar(BuildContext context, String q) async {
  final r = await apiDe(context).get('/clientes', {'q': q.trim(), 'activo': true, 'porPagina': 50}) as Map<String, dynamic>;
  return (r['datos'] as List).cast<Map<String, dynamic>>();
}

class PestanaClientes extends StatefulWidget {
  const PestanaClientes({super.key});

  @override
  State<PestanaClientes> createState() => _PestanaClientesState();
}

class _PestanaClientesState extends State<PestanaClientes> {
  final _vista = GlobalKey<VistaAsyncState<List<Map<String, dynamic>>>>();
  final _q = TextEditingController();
  Timer? _espera;

  @override
  void dispose() {
    _espera?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _escribir(String _) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 400), () => _vista.currentState?.recargar());
  }

  Future<void> _ir(Widget p) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => p));
    _vista.currentState?.recargar();
  }

  @override
  Widget build(BuildContext context) {
    final gestionar = usuarioDe(context).puede('clientes.gestionar');
    return Scaffold(
      floatingActionButton: gestionar
          ? FloatingActionButton.extended(
              onPressed: () => _ir(const FormCliente()),
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Nuevo cliente'),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _q,
            onChanged: _escribir,
            decoration: const InputDecoration(hintText: 'Buscar por nombre, código, NIT o teléfono', prefixIcon: Icon(Icons.search)),
          ),
        ),
        Expanded(
          child: VistaAsync<List<Map<String, dynamic>>>(
            key: _vista,
            cargar: () => _buscar(context, _q.text),
            builder: (context, lista, _) => lista.isEmpty
                ? const Mensaje(icono: Icons.storefront_outlined, texto: 'No se encontraron clientes.')
                : ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
                    for (final c in lista) _TarjetaCliente(cliente: c, onTap: () => _ir(DetalleCliente(id: c['id'] as String))),
                  ]),
          ),
        ),
      ]),
    );
  }
}

class _TarjetaCliente extends StatelessWidget {
  const _TarjetaCliente({required this.cliente, this.onTap});

  final Map<String, dynamic> cliente;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = cliente;
    final sub = [if (c['direccion'] != null) '${c['direccion']}', if (c['telefono'] != null) '${c['telefono']}'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloque(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(children: [
          _Avatar(url: c['fotoUrl'] as String?, nombre: '${c['nombre']}'),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${c['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              if (c['codigo'] != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: CodigoCliente(codigo: '${c['codigo']}'),
                ),
              if (sub.isNotEmpty)
                Text(sub.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
            ]),
          ),
          if (c['latitud'] == null) const Icon(Icons.location_off_outlined, size: 18, color: Marca.tintaSuave),
        ]),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.url, required this.nombre, this.radio = 22});

  final String? url;
  final String nombre;
  final double radio;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radio,
      backgroundColor: Marca.oro.withValues(alpha: 0.35),
      foregroundImage: url != null ? NetworkImage(url!) : null,
      child: Text(nombre.isEmpty ? '?' : nombre[0].toUpperCase(), style: const TextStyle(color: Marca.verde, fontWeight: FontWeight.w700)),
    );
  }
}

/// Insignia con el código de cliente CRISOY (p. ej. CRISOY-0001).
class CodigoCliente extends StatelessWidget {
  const CodigoCliente({super.key, required this.codigo, this.grande = false});

  final String codigo;
  final bool grande;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: grande ? 10 : 7, vertical: grande ? 4 : 2),
      decoration: BoxDecoration(
        color: Marca.oro.withValues(alpha: 0.22),
        border: Border.all(color: Marca.oro),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        codigo,
        style: TextStyle(
          fontSize: grande ? 15 : 11.5,
          fontWeight: FontWeight.w800,
          color: Marca.verde,
          letterSpacing: 0.6,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Código del cliente en su ficha. No todos tienen: quien gestiona clientes lo genera a pedido.
class _FilaCodigo extends StatelessWidget {
  const _FilaCodigo({required this.cliente, required this.gestionar, required this.alGenerar});

  final Map<String, dynamic> cliente;
  final bool gestionar;
  final Future<void> Function() alGenerar;

  Future<void> _generar(BuildContext context) async {
    final ok = await confirmar(
      context,
      'Generar código de cliente',
      'Se asignará a ${cliente['nombre']} el siguiente código correlativo de CRISOY (p. ej. CRISOY-0001).\n\n'
          'El código queda fijo y no se puede cambiar después.',
      si: 'Generar',
    );
    if (!ok || !context.mounted) return;
    final r = await ejecutar(context, () => apiDe(context).post('/clientes/${cliente['id']}/codigo'));
    if (r is Map && context.mounted) {
      avisar(context, 'Código asignado: ${r['codigo']}');
      await alGenerar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final codigo = cliente['codigo'] as String?;
    if (codigo != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            const Text('Código', style: TextStyle(color: Marca.tintaSuave)),
            const Spacer(),
            CodigoCliente(codigo: codigo, grande: true),
            IconButton(
              tooltip: 'Copiar código',
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: codigo));
                if (context.mounted) avisar(context, 'Código copiado');
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
            ),
          ],
        ),
      );
    }
    if (!gestionar) return const Dato('Código', 'Sin código');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          const Expanded(child: Text('Sin código de cliente', style: TextStyle(color: Marca.tintaSuave))),
          OutlinedButton.icon(
            onPressed: () => _generar(context),
            icon: const Icon(Icons.qr_code_2, size: 18),
            label: const Text('Generar código'),
          ),
        ],
      ),
    );
  }
}

/// Buscador de clientes para la venta. Permite crear uno nuevo si no existe.
Future<Map<String, dynamic>?> elegirCliente(BuildContext context) {
  return Navigator.push<Map<String, dynamic>>(context, MaterialPageRoute(builder: (_) => const _ElegirCliente()));
}

class _ElegirCliente extends StatefulWidget {
  const _ElegirCliente();

  @override
  State<_ElegirCliente> createState() => _ElegirClienteState();
}

class _ElegirClienteState extends State<_ElegirCliente> {
  final _vista = GlobalKey<VistaAsyncState<List<Map<String, dynamic>>>>();
  final _q = TextEditingController();
  Timer? _espera;

  @override
  void dispose() {
    _espera?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _nuevo() async {
    final c = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => FormCliente(nombreInicial: _q.text.trim())),
    );
    if (c != null && mounted) Navigator.pop(context, c);
  }

  @override
  Widget build(BuildContext context) {
    final gestionar = usuarioDe(context).puede('clientes.gestionar');
    return Scaffold(
      appBar: AppBar(title: const Text('Elegir cliente')),
      floatingActionButton: gestionar
          ? FloatingActionButton.extended(onPressed: _nuevo, icon: const Icon(Icons.add), label: const Text('Nuevo'))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _q,
            autofocus: true,
            onChanged: (_) {
              _espera?.cancel();
              _espera = Timer(const Duration(milliseconds: 400), () => _vista.currentState?.recargar());
            },
            decoration: const InputDecoration(hintText: 'Buscar cliente', prefixIcon: Icon(Icons.search)),
          ),
        ),
        Expanded(
          child: VistaAsync<List<Map<String, dynamic>>>(
            key: _vista,
            cargar: () => _buscar(context, _q.text),
            builder: (context, lista, _) => lista.isEmpty
                ? const Mensaje(icono: Icons.storefront_outlined, texto: 'Sin resultados.')
                : ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
                    for (final c in lista) _TarjetaCliente(cliente: c, onTap: () => Navigator.pop(context, c)),
                  ]),
          ),
        ),
      ]),
    );
  }
}

class DetalleCliente extends StatelessWidget {
  const DetalleCliente({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final gestionar = usuarioDe(context).puede('clientes.gestionar');
    return Scaffold(
      appBar: AppBar(title: const Text('Cliente')),
      body: VistaAsync<Map<String, dynamic>>(
        cargar: () async => await apiDe(context).get('/clientes/$id') as Map<String, dynamic>,
        builder: (context, c, recargar) {
          final r = (c['resumen'] as Map?)?.cast<String, dynamic>() ?? const {};
          final ventas = (c['ventas'] as List? ?? const []).cast<Map<String, dynamic>>();
          return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
            Bloque(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  _Avatar(url: c['fotoUrl'] as String?, nombre: '${c['nombre']}', radio: 30),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text('${c['nombre']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Marca.verde)),
                  ),
                  if (gestionar)
                    IconButton(
                      tooltip: 'Editar',
                      onPressed: () async {
                        final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => FormCliente(cliente: c)));
                        if (r != null) recargar();
                      },
                      icon: const Icon(Icons.edit_outlined),
                    ),
                ]),
                const SizedBox(height: 8),
                _FilaCodigo(cliente: c, gestionar: gestionar, alGenerar: recargar),
                if (c['nitCi'] != null) Dato('NIT / CI', '${c['nitCi']}'),
                if (c['telefono'] != null) Dato('Teléfono', '${c['telefono']}'),
                if (c['direccion'] != null) Dato('Dirección', '${c['direccion']}'),
                if (c['referencia'] != null) Dato('Referencia', '${c['referencia']}'),
                Dato('Ubicación', c['latitud'] != null ? 'Registrada' : 'Sin ubicación'),
              ]),
            ),
            const Titulo('Resumen'),
            Bloque(
              child: Column(children: [
                Dato('Compras', '${r['compras'] ?? 0}'),
                Dato('Total comprado', bs(r['totalComprado']), fuerte: true),
                Dato('Ventas retiradas', '${r['retiradas'] ?? 0}'),
                Dato('Última compra', r['ultimaCompra'] == null ? '—' : fechaHora(r['ultimaCompra'])),
              ]),
            ),
            if (ventas.isNotEmpty) ...[
              const Titulo('Últimas ventas'),
              for (final v in ventas)
                TarjetaVenta(
                  venta: v,
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => DetalleVenta(id: v['id'] as String)));
                    recargar();
                  },
                ),
            ],
          ]);
        },
      ),
    );
  }
}

/// Alta o edición de cliente, con ubicación GPS y foto de la tienda. Devuelve el cliente guardado.
class FormCliente extends StatefulWidget {
  const FormCliente({super.key, this.cliente, this.nombreInicial});

  final Map<String, dynamic>? cliente;
  final String? nombreInicial;

  @override
  State<FormCliente> createState() => _FormClienteState();
}

class _FormClienteState extends State<FormCliente> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.cliente?['nombre'] as String? ?? widget.nombreInicial);
  late final _nit = TextEditingController(text: widget.cliente?['nitCi'] as String?);
  late final _tel = TextEditingController(text: widget.cliente?['telefono'] as String?);
  late final _dir = TextEditingController(text: widget.cliente?['direccion'] as String?);
  late final _ref = TextEditingController(text: widget.cliente?['referencia'] as String?);
  late double? _lat = widget.cliente?['latitud'] == null ? null : aNum(widget.cliente!['latitud']);
  late double? _lng = widget.cliente?['longitud'] == null ? null : aNum(widget.cliente!['longitud']);
  late String? _fotoUrl = widget.cliente?['fotoUrl'] as String?;
  File? _foto;
  bool _gps = false;
  bool _generarCodigo = false;

  @override
  void dispose() {
    for (final c in [_nombre, _nit, _tel, _dir, _ref]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _ubicar() async {
    setState(() => _gps = true);
    final p = await ubicacionActual();
    if (!mounted) return;
    setState(() {
      _gps = false;
      if (p != null) {
        _lat = p.latitude;
        _lng = p.longitude;
      }
    });
    if (p == null) avisar(context, 'No se pudo obtener la ubicación. Revise el GPS y los permisos.', error: true);
  }

  Future<void> _elegirFoto() async {
    final f = await elegirFoto(context);
    if (f != null) setState(() => _foto = f);
  }

  String? _o(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final api = apiDe(context);
    final r = await ejecutar(context, () async {
      if (_foto != null) {
        _fotoUrl = await api.subirImagen(_foto!, 'cliente');
        // Ya subida: si se pierde la respuesta y se reintenta, va el mismo cuerpo (misma clave de
        // idempotencia) y no se crea el cliente dos veces
        _foto = null;
      }
      final cuerpo = {
        'nombre': _nombre.text.trim(),
        'nitCi': _o(_nit),
        'telefono': _o(_tel),
        'direccion': _o(_dir),
        'referencia': _o(_ref),
        'latitud': _lat,
        'longitud': _lng,
        'fotoUrl': _fotoUrl,
        if (_generarCodigo) 'generarCodigo': true,
      };
      final id = widget.cliente?['id'];
      return id == null ? await api.post('/clientes', cuerpo) : await api.patch('/clientes/$id', cuerpo);
    }, exito: 'Cliente guardado');
    if (r is Map && mounted) Navigator.pop(context, r.cast<String, dynamic>());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.cliente == null ? 'Nuevo cliente' : 'Editar cliente')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: GestureDetector(
              onTap: _elegirFoto,
              child: CircleAvatar(
                radius: 44,
                backgroundColor: Marca.oro.withValues(alpha: 0.35),
                foregroundImage: _foto != null ? FileImage(_foto!) : (_fotoUrl != null ? NetworkImage(_fotoUrl!) : null),
                child: const Icon(Icons.add_a_photo_outlined, color: Marca.verde),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Center(child: Text('Foto de la tienda (opcional)', style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave))),
          const SizedBox(height: 16),
          TextFormField(
            controller: _nombre,
            decoration: const InputDecoration(labelText: 'Nombre de la tienda o cliente *'),
            textCapitalization: TextCapitalization.words,
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.length < 2) return 'Al menos 2 caracteres';
              if (t.length > 120) return 'Máximo 120 caracteres';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nit,
            maxLength: 20,
            decoration: const InputDecoration(labelText: 'NIT / CI', counterText: ''),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _tel,
            keyboardType: TextInputType.phone,
            maxLength: 20,
            decoration: const InputDecoration(labelText: 'Teléfono', counterText: ''),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _dir, maxLength: 500, decoration: const InputDecoration(labelText: 'Dirección', counterText: '')),
          const SizedBox(height: 12),
          TextFormField(
            controller: _ref,
            maxLength: 500,
            decoration: const InputDecoration(labelText: 'Referencia (p. ej. frente a la plaza)', counterText: ''),
          ),
          const SizedBox(height: 16),
          if (widget.cliente?['codigo'] != null)
            Bloque(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(children: [
                const Icon(Icons.qr_code_2, color: Marca.verde),
                const SizedBox(width: 10),
                const Expanded(child: Text('Código de cliente', style: TextStyle(fontWeight: FontWeight.w600))),
                CodigoCliente(codigo: '${widget.cliente!['codigo']}', grande: true),
              ]),
            )
          else
            Bloque(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(children: [
                const Icon(Icons.qr_code_2, color: Marca.verde),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Asignar código CRISOY', style: TextStyle(fontWeight: FontWeight.w600)),
                      Text('Opcional · No todos los clientes lo necesitan', style: TextStyle(fontSize: 12, color: Marca.tintaSuave)),
                    ],
                  ),
                ),
                Switch(value: _generarCodigo, onChanged: (v) => setState(() => _generarCodigo = v)),
              ]),
            ),
          const SizedBox(height: 12),
          Bloque(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(children: [
              Icon(_lat != null ? Icons.location_on : Icons.location_off_outlined, color: Marca.verde),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _lat != null ? '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}' : 'Sin ubicación',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: _gps ? null : _ubicar,
                icon: _gps
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.my_location),
                label: Text(_lat != null ? 'Actualizar' : 'Tomar aquí'),
              ),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: BarraAccion(texto: 'Guardar', onPressed: _guardar),
    );
  }
}
