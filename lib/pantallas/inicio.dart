import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/sesion.dart';
import '../tema.dart';
import '../util/formato.dart';
import '../widgets/comunes.dart';
import 'almacen/almacen.dart';
import 'cambiar_password.dart';
import 'clientes/clientes.dart';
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

class _InicioState extends State<Inicio> {
  int _indice = 0;

  /// Sube tras una venta rápida para que las pestañas recarguen (stock y lista de ventas).
  int _version = 0;

  List<_Seccion> _secciones(Usuario u) => [
        if (u.puede('jornadas.ver'))
          _Seccion(u.esVendedor ? 'Mi jornada' : 'Jornadas', Icons.local_shipping_outlined, const PestanaJornadas()),
        if (u.puede('ventas.ver')) const _Seccion('Ventas', Icons.receipt_long_outlined, PestanaVentas()),
        if (u.puede('clientes.ver')) const _Seccion('Clientes', Icons.storefront_outlined, PestanaClientes()),
        if (u.puedeAlguno(const ['inventario.ver', 'produccion.ver', 'granel.ver', 'insumos.ver']))
          const _Seccion('Almacén', Icons.warehouse_outlined, PestanaAlmacen()),
      ];

  /// Venta rápida desde el menú inferior: abre la venta en la jornada abierta del vendedor.
  Future<void> _venderRapido() async {
    final r = await ejecutar(context, () => apiDe(context).get('/jornadas', {'estado': 'ABIERTA', 'porPagina': 10}));
    if (r is! Map || !mounted) return;
    final lista = (r['datos'] as List).cast<Map<String, dynamic>>();
    if (lista.isEmpty) return avisar(context, 'No tiene una jornada abierta. El almacén la abre al cargar su vehículo.', error: true);
    final j = lista.length == 1
        ? lista.first
        : await showDialog<Map<String, dynamic>>(
            context: context,
            builder: (c) => SimpleDialog(title: const Text('¿En qué jornada?'), children: [
              for (final j in lista)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(c, j),
                  child: Text('${j['vehiculo']?['placa'] ?? '—'} · ${dia(j['fecha'])}'),
                ),
            ]),
          );
    if (j == null || !mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => NuevaVenta(jornadaId: j['id'] as String)));
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final u = context.watch<Sesion>().usuario!;
    final secciones = _secciones(u);
    final i = _indice.clamp(0, secciones.isEmpty ? 0 : secciones.length - 1);
    // Botón "Vender" al centro del menú (solo el vendedor); no es una pestaña, abre la venta
    final vender = u.esVendedor && u.puede('ventas.crear') && secciones.isNotEmpty ? (secciones.length + 1) ~/ 2 : -1;
    int aSeccion(int n) => vender >= 0 && n > vender ? n - 1 : n;

    return Scaffold(
      appBar: AppBar(
        title: Text(secciones.isEmpty ? 'CRISOY' : secciones[i].titulo),
        actions: [_MenuCuenta(usuario: u)],
      ),
      body: secciones.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Su usuario no tiene módulos habilitados para la app. Pida al Administrador que revise sus permisos.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : IndexedStack(index: i, children: [
              for (final s in secciones) KeyedSubtree(key: ValueKey('${s.titulo}-$_version'), child: s.pantalla),
            ]),
      bottomNavigationBar: secciones.length + (vender >= 0 ? 1 : 0) < 2
          ? null
          : NavigationBar(
              selectedIndex: vender >= 0 && i >= vender ? i + 1 : i,
              backgroundColor: Colors.white,
              indicatorColor: Marca.oro.withValues(alpha: 0.5),
              onDestinationSelected: (n) => n == vender ? _venderRapido() : setState(() => _indice = aSeccion(n)),
              destinations: [
                for (final (n, s) in secciones.indexed) ...[
                  if (n == vender) const _BotonVender(),
                  NavigationDestination(icon: Icon(s.icono), label: s.titulo),
                ],
                if (vender == secciones.length) const _BotonVender(),
              ],
            ),
    );
  }
}

/// Destino del menú inferior que resalta la venta rápida.
class _BotonVender extends StatelessWidget {
  const _BotonVender();

  @override
  Widget build(BuildContext context) {
    return NavigationDestination(
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(color: Marca.verde, shape: BoxShape.circle),
        child: const Icon(Icons.add_shopping_cart, color: Colors.white, size: 22),
      ),
      label: 'Vender',
      tooltip: 'Registrar una venta',
    );
  }
}

class _MenuCuenta extends StatelessWidget {
  const _MenuCuenta({required this.usuario});

  final Usuario usuario;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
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
          await context.read<Sesion>().cerrar();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(usuario.nombre, style: const TextStyle(fontWeight: FontWeight.w700, color: Marca.tinta)),
            Text(usuario.rolPrincipal, style: const TextStyle(fontSize: 12, color: Marca.tintaSuave)),
          ]),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'password', child: Text('Cambiar contraseña')),
        const PopupMenuItem(value: 'salir', child: Text('Cerrar sesión')),
      ],
    );
  }
}
