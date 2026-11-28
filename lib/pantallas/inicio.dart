import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/sesion.dart';
import '../tema.dart';
import '../util/formato.dart';
import '../widgets/comunes.dart';
import 'almacen/almacen.dart';
import 'cambiar_password.dart';
import 'clientes/clientes.dart';
import 'jornadas/cierre.dart';
import 'jornadas/jornadas.dart';
import 'ventas/ventas.dart';

class _Seccion {
  const _Seccion(this.titulo, this.icono, this.pantalla);

  final String titulo;
  final IconData icono;
  final Widget pantalla;
}

/// Pestañas según los permisos del usuario (los roles se editan en el panel web).
class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> with WidgetsBindingObserver {
  /// Se fija en el primer build según el rol (null = aún sin elegir).
  int? _indice;

  /// Sube tras una venta rápida para que las pestañas recarguen (stock y lista de ventas).
  int _version = 0;

  @override
  void initState() {
    super.initState();
    misJornadasAbiertas.value = null;
    misJornadasAbiertas.addListener(_alCambiarJornadas);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _consultarJornadas());
  }

  @override
  void dispose() {
    misJornadasAbiertas.removeListener(_alCambiarJornadas);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Al volver a la app: el almacén o el encargado pudo abrirle (o cerrarle) la jornada
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) _consultarJornadas();
  }

  void _alCambiarJornadas() {
    if (mounted) setState(() {});
  }

  Future<void> _consultarJornadas() async {
    if (!mounted || !(context.read<Sesion>().usuario?.esVendedor ?? false)) return;
    try {
      await cargarMisJornadas(context);
    } catch (_) {
      // Sin conexión: se vuelve a intentar al cambiar de pestaña o al volver a la app
    }
  }

  /// Elige la jornada si tiene más de una abierta.
  Future<Map<String, dynamic>?> _elegirJornada(List<Map<String, dynamic>> lista) async {
    if (lista.length == 1) return lista.first;
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('¿En qué jornada?'),
        children: [
          for (final j in lista)
            SimpleDialogOption(onPressed: () => Navigator.pop(c, j), child: Text('${j['vehiculo']?['placa'] ?? '—'} · ${dia(j['fecha'])}')),
        ],
      ),
    );
  }

  /// «Cerrar jornada» desde el menú inferior.
  Future<void> _cerrarJornada() async {
    final j = await _elegirJornada(misJornadasAbiertas.value ?? const []);
    if (j == null || !mounted) return;
    await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => CierreJornada(id: j['id'] as String)));
    if (!mounted) return;
    await _consultarJornadas();
    if (mounted) setState(() => _version++);
  }

  List<_Seccion> _secciones(Usuario u) => [
    if (u.puede('jornadas.ver')) _Seccion(u.esVendedor ? 'Mi jornada' : 'Jornadas', Icons.local_shipping_outlined, const PestanaJornadas()),
    if (u.puede('ventas.ver')) const _Seccion('Ventas', Icons.receipt_long_outlined, PestanaVentas()),
    if (u.puede('clientes.ver')) const _Seccion('Clientes', Icons.storefront_outlined, PestanaClientes()),
    if (u.puedeAlguno(const ['inventario.ver', 'produccion.ver', 'granel.ver', 'insumos.ver']))
      const _Seccion('Almacén', Icons.warehouse_outlined, PestanaAlmacen()),
  ];

  /// Modal centrado: sin jornada abierta no se puede vender.
  Future<void> _sinJornada() => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.local_shipping_outlined, color: Marca.tomate, size: 40),
      title: const Text('No tiene una jornada abierta', textAlign: TextAlign.center),
      content: const Text('Para vender necesita una jornada abierta.', textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Entendido'))],
    ),
  );

  /// Venta rápida desde el menú inferior: abre la venta en la jornada abierta del vendedor.
  Future<void> _venderRapido({bool porVoz = false}) async {
    final lista = await ejecutar(context, () => cargarMisJornadas(context));
    if (lista == null || !mounted) return;
    if (lista.isEmpty) return _sinJornada();
    final j = await _elegirJornada(lista);
    if (j == null || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NuevaVenta(jornadaId: j['id'] as String, abrirVozDirecto: porVoz),
      ),
    );
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final u = context.watch<Sesion>().usuario!;
    final secciones = _secciones(u);
    // Al entrar, el personal de almacén (no vendedor) empieza en la pestaña Almacén
    if (_indice == null) {
      final almacen = secciones.indexWhere((s) => s.titulo == 'Almacén');
      _indice = !u.esVendedor && almacen >= 0 ? almacen : 0;
    }
    final i = _indice!.clamp(0, secciones.isEmpty ? 0 : secciones.length - 1);
    final jornadas = u.esVendedor ? misJornadasAbiertas.value ?? const <Map<String, dynamic>>[] : const <Map<String, dynamic>>[];
    final puedeVender = u.esVendedor && u.puede('ventas.crear') && jornadas.isNotEmpty;
    final puedeCerrar = jornadas.isNotEmpty && u.puedeAlguno(const ['jornadas.cerrar', 'jornadas.cerrar_propia']);
    // Botón "Vender" al centro del menú (solo el vendedor con jornada abierta); no es una pestaña, abre la venta
    final vender = puedeVender && secciones.isNotEmpty ? (secciones.length + 1) ~/ 2 : -1;
    int aSeccion(int n) => vender >= 0 && n > vender ? n - 1 : n;
    final lateral = MediaQuery.sizeOf(context).width >= 840 && MediaQuery.sizeOf(context).height >= 480;
    final mostrarNavegacion = secciones.length + (vender >= 0 ? 1 : 0) >= 2;
    final seleccionado = vender >= 0 && i >= vender ? i + 1 : i;
    // Botón "Cerrar jornada" al final del menú (solo con jornada abierta); tampoco es una pestaña
    final cerrar = puedeCerrar && mostrarNavegacion ? secciones.length + (vender >= 0 ? 1 : 0) : -1;
    void seleccionar(int n) {
      if (n == vender) {
        _venderRapido();
        return;
      }
      if (n == cerrar) {
        _cerrarJornada();
        return;
      }
      setState(() => _indice = aSeccion(n));
      _consultarJornadas();
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Marca.verde,
        foregroundColor: Colors.white,
        leading: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 0, 10),
          child: ClipOval(
            child: Image.asset('assets/logo.webp', semanticLabel: 'CRISOY', fit: BoxFit.cover),
          ),
        ),
        title: AnimatedSwitcher(
          duration: duracionUI(context),
          layoutBuilder: (actual, anteriores) => Stack(
            alignment: Alignment.centerLeft,
            children: [
              ...anteriores.map((w) => ExcludeSemantics(child: w)),
              ?actual,
            ],
          ),
          child: Text(secciones.isEmpty ? 'CRISOY' : secciones[i].titulo, key: ValueKey(i)),
        ),
        actions: [
          if (puedeVender)
            IconButton(
              icon: const Icon(Icons.mic, color: Marca.oro),
              tooltip: 'Venta rápida por voz con IA',
              onPressed: () => _venderRapido(porVoz: true),
            ),
          _MenuCuenta(usuario: u),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Row(
          children: [
            if (lateral && mostrarNavegacion)
              NavigationRail(
                extended: true,
                minExtendedWidth: 208,
                selectedIndex: seleccionado,
                onDestinationSelected: seleccionar,
                destinations: [
                  for (final (n, s) in secciones.indexed) ...[
                    if (n == vender) const NavigationRailDestination(icon: _IconoVender(), label: Text('Vender')),
                    NavigationRailDestination(icon: Icon(s.icono), label: Text(s.titulo)),
                  ],
                  if (vender == secciones.length) const NavigationRailDestination(icon: _IconoVender(), label: Text('Vender')),
                  if (cerrar >= 0)
                    const NavigationRailDestination(
                      icon: _IconoCerrar(),
                      label: Text(
                        'Jornada',
                        style: TextStyle(color: Marca.tomate, fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: secciones.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Text(
                              'Su usuario no tiene módulos habilitados para la app. Pida al Administrador que revise sus permisos.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : IndexedStack(
                          index: i,
                          children: [
                            for (final (n, s) in secciones.indexed)
                              TickerMode(key: ValueKey('${s.titulo}-$_version'), enabled: n == i, child: s.pantalla),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: !mostrarNavegacion || lateral
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                color: Marca.verde,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [BoxShadow(color: Marca.verde.withValues(alpha: 0.18), offset: const Offset(0, -4), blurRadius: 18)],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: NavigationBar(
                  selectedIndex: seleccionado,
                  animationDuration: duracionUI(context),
                  onDestinationSelected: seleccionar,
                  destinations: [
                    for (final (n, s) in secciones.indexed) ...[
                      if (n == vender) const _BotonVender(),
                      NavigationDestination(icon: Icon(s.icono), label: s.titulo),
                    ],
                    if (vender == secciones.length) const _BotonVender(),
                    if (cerrar >= 0) const NavigationDestination(icon: _IconoCerrar(), label: 'Jornada', tooltip: 'Cerrar mi jornada'),
                  ],
                ),
              ),
            ),
    );
  }
}

/// Destino del menú inferior que resalta la venta rápida.
class _BotonVender extends StatelessWidget {
  const _BotonVender();

  @override
  Widget build(BuildContext context) {
    return const NavigationDestination(icon: _IconoVender(), label: 'Vender', tooltip: 'Registrar una venta');
  }
}

class _IconoVender extends StatelessWidget {
  const _IconoVender();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(8),
    decoration: const BoxDecoration(color: Marca.oro, shape: BoxShape.circle),
    child: const Icon(Icons.add_shopping_cart, color: Marca.verde, size: 24),
  );
}

/// Botón rojo del menú inferior para cerrar la jornada abierta.
class _IconoCerrar extends StatelessWidget {
  const _IconoCerrar();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(8),
    decoration: const BoxDecoration(color: Marca.tomate, shape: BoxShape.circle),
    child: const Icon(Icons.lock_outline, color: Colors.white, size: 24),
  );
}

class _MenuCuenta extends StatelessWidget {
  const _MenuCuenta({required this.usuario});

  final Usuario usuario;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Mi cuenta',
      icon: CircleAvatar(
        radius: 16,
        backgroundColor: Marca.oro,
        child: Text(
          usuario.nombre.isEmpty ? '?' : usuario.nombre[0].toUpperCase(),
          style: const TextStyle(color: Marca.tinta, fontWeight: FontWeight.w700),
        ),
      ),
      onSelected: (v) async {
        if (v == 'password') {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const PantallaCambiarPassword()));
        } else if (v == 'salir') {
          final sesion = context.read<Sesion>();
          if (await confirmar(context, 'Cerrar sesión', '¿Está seguro de que quiere cerrar sesión?', si: 'Cerrar sesión')) {
            await sesion.cerrar();
          }
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                usuario.nombre,
                style: const TextStyle(fontWeight: FontWeight.w700, color: Marca.tinta),
              ),
              Text(usuario.rolPrincipal, style: const TextStyle(fontSize: 12, color: Marca.tintaSuave)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'password', child: Text('Cambiar contraseña')),
        const PopupMenuItem(value: 'salir', child: Text('Cerrar sesión')),
      ],
    );
  }
}
