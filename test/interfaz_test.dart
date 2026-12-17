import 'dart:io';

import 'package:cris_app/api/cliente_api.dart';
import 'package:cris_app/api/sesion.dart';
import 'package:cris_app/pantallas/almacen/almacen.dart';
import 'package:cris_app/pantallas/cambiar_password.dart';
import 'package:cris_app/pantallas/inicio.dart';
import 'package:cris_app/pantallas/login.dart';
import 'package:cris_app/pantallas/jornadas/jornadas.dart';
import 'package:cris_app/pantallas/recuperar_password.dart';
import 'package:cris_app/pantallas/ventas/ventas.dart';
import 'package:cris_app/tema.dart';
import 'package:cris_app/widgets/cantidades.dart';
import 'package:cris_app/widgets/comunes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _BindingVisual extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

const _mensajeRecuperar =
    'Si la cuenta existe y tiene un correo registrado, recibirá un enlace para crear una nueva contraseña.';

// Datos locales de prueba: ninguna petición ni escritura al servidor real.
class _ApiPrueba extends ClienteApi {
  _ApiPrueba({this.conDatos = false, this.conJornada = false});

  final bool conDatos;

  /// El vendedor tiene una jornada abierta.
  final bool conJornada;
  final consultas = <String>[];

  /// Cuerpos enviados a «recuperar contraseña» y, si se indica, el error con que responde.
  final recuperaciones = <Object?>[];
  ApiError? errorRecuperar;

  @override
  Future<dynamic> post(String ruta, [Object? cuerpo, Duration? espera]) async {
    if (ruta != '/auth/recuperar') throw StateError('Ruta de prueba no prevista: $ruta');
    recuperaciones.add(cuerpo);
    if (errorRecuperar != null) throw errorRecuperar!;
    return {'ok': true, 'mensaje': _mensajeRecuperar};
  }

  @override
  Future<dynamic> get(String ruta, [Map<String, dynamic>? consulta]) async {
    consultas.add(ruta);
    return switch (ruta) {
      '/jornadas' => {
        'datos': <Map<String, dynamic>>[
          if (conJornada)
            {
              'id': 'prueba',
              'estado': 'ABIERTA',
              'fecha': '2026-10-23T00:00:00Z',
              'vehiculo': {'placa': '1234-ABC'},
            },
        ],
      },
      '/ventas' => {
        'datos': <Map<String, dynamic>>[
          if (conDatos)
            {
              'id': 'venta-prueba',
              'numero': 124,
              'fecha': '2026-10-23T14:30:00Z',
              'estado': 'COBRADA',
              'total': 1250,
              'cliente': {'nombre': 'Cliente de prueba'},
            },
        ],
        'pagina': 1,
        'paginas': 1,
        'totalMonto': conDatos ? 1250 : 0,
      },
      '/jornadas/prueba' => {
        'id': 'prueba',
        'estado': 'ABIERTA',
        'vendedorId': 'prueba-visual',
        'fecha': '2026-10-23T00:00:00Z',
        'vehiculo': {'placa': '1234-ABC'},
        'vendedor': {'nombre': 'Usuario de prueba'},
        'almacen': {'nombre': 'Almacén de prueba'},
        'stock': [
          {'producto': 'Aceite de soya', 'paquetes': 48},
        ],
        'dinero': {'totalVendido': 1250, 'efectivo': 900, 'qrVerificado': 200, 'qrPendiente': 150},
      },
      '/clientes' => {'datos': <Map<String, dynamic>>[]},
      '/almacenes' || '/inventario/existencias' || '/productos' => <Map<String, dynamic>>[],
      _ => throw StateError('Ruta de prueba no prevista: $ruta'),
    };
  }
}

Sesion _sesion(_ApiPrueba api, {bool vendedor = false}) => Sesion(api)
  ..estado = EstadoSesion.dentro
  ..usuario = Usuario.desde({
    'id': 'prueba-visual',
    'nombre': 'Usuario de prueba',
    'roles': [vendedor ? 'VENDEDOR' : 'ALMACENERO'],
    'permisos': [
      'jornadas.ver',
      'ventas.ver',
      'clientes.ver',
      'inventario.ver',
      'produccion.ver',
      'granel.ver',
      'insumos.ver',
      if (vendedor) 'ventas.crear',
      if (vendedor) 'jornadas.cerrar_propia',
    ],
  });

Future<void> _montar(
  WidgetTester tester,
  Widget pantalla, {
  Size size = const Size(390, 844),
  double escala = 1,
  bool sinMovimiento = false,
  Sesion? sesion,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ChangeNotifierProvider<Sesion>(
      create: (_) => sesion ?? _sesion(_ApiPrueba()),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: temaCrisoy(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(escala), disableAnimations: sinMovimiento),
          child: child!,
        ),
        home: pantalla,
      ),
    ),
  );
  await tester.runAsync(() => precacheImage(const AssetImage('assets/logo.webp'), tester.element(find.byType(MaterialApp))));
  await tester.pumpAndSettle();
}

Future<void> _captura(WidgetTester tester, String nombre) async {
  if (!const bool.fromEnvironment('CAPTURAR_UI')) return;
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('../.impeccable/review/$nombre.png'));
}

void main() {
  _BindingVisual();
  setUpAll(() async {
    final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    for (final (familia, archivos) in [
      ('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']),
      ('MaterialIcons', ['MaterialIcons-Regular.otf']),
    ]) {
      final loader = FontLoader(familia);
      for (final archivo in archivos) {
        final bytes = File('$dir/$archivo').readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      }
      await loader.load();
    }
  });

  testWidgets('navegación conserva búsqueda y peticiones al cambiar de tamaño', (tester) async {
    final api = _ApiPrueba();
    await _montar(tester, const Inicio(), sesion: _sesion(api));
    await tester.tap(find.text('Clientes').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Consulta conservada');
    await tester.pumpAndSettle(const Duration(milliseconds: 450));
    final consultas = api.consultas.length;
    await tester.tap(find.text('Almacén').last);
    await tester.pumpAndSettle();
    await _captura(tester, 'almacen-movil');
    tester.view.physicalSize = const Size(1180, 820);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await _captura(tester, 'almacen-amplio');
    await tester.tap(find.text('Clientes').last);
    await tester.pumpAndSettle();
    expect(find.text('Consulta conservada'), findsOneWidget);
    expect(api.consultas.length, consultas);
    expect(tester.takeException(), isNull);
  });

  testWidgets('KPI conservan importes y paquetes con ancho pequeño y texto grande', (tester) async {
    await _montar(tester, const DetalleJornada(id: 'prueba'), sesion: _sesion(_ApiPrueba(conDatos: true)));
    expect(find.text('Bs 1.250,00'), findsOneWidget);
    expect(find.descendant(of: find.byType(Indicador), matching: find.text('48 paq.')), findsOneWidget);
    await _captura(tester, 'jornada-kpi');
    await tester.drag(find.byType(ListView).first, const Offset(0, -380));
    await tester.pumpAndSettle();
    expect(find.text('QR por verificar'), findsOneWidget);
    expect(find.text('Bs 150,00'), findsOneWidget);
    await _captura(tester, 'jornada-qr');
    await _montar(
      tester,
      const DetalleJornada(id: 'prueba'),
      size: const Size(320, 740),
      escala: 2,
      sesion: _sesion(_ApiPrueba(conDatos: true)),
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('total de ventas destacado usa el total existente', (tester) async {
    await _montar(
      tester,
      Scaffold(
        appBar: AppBar(title: const Text('Ventas')),
        body: const PestanaVentas(),
      ),
      sesion: _sesion(_ApiPrueba(conDatos: true)),
    );
    expect(find.text('Total de ventas'), findsOneWidget);
    expect(find.text('Bs 1.250,00'), findsNWidgets(2));
    await _captura(tester, 'ventas-kpi');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Existencias mantiene abrir y volver durante el Hero', (tester) async {
    await _montar(tester, const Inicio());
    await tester.tap(find.text('Almacén').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Existencias'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.text('No hay productos activos.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Aceite a granel'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin jornada abierta no aparecen Vender, la voz ni Cerrar jornada', (tester) async {
    await _montar(tester, const Inicio(), sesion: _sesion(_ApiPrueba(), vendedor: true));
    expect(find.text('Vender'), findsNothing);
    expect(find.byIcon(Icons.mic), findsNothing);
    expect(find.byTooltip('Cerrar mi jornada'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('con jornada abierta: Vender y Cerrar jornada (al final) en móvil y lateral', (tester) async {
    await _montar(tester, const Inicio(), sesion: _sesion(_ApiPrueba(conJornada: true), vendedor: true));
    expect(find.text('Vender'), findsOneWidget);
    expect(find.byTooltip('Venta rápida por voz con IA'), findsOneWidget);
    final barra = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect((barra.destinations.last as NavigationDestination).label, 'Jornada');
    expect(find.text('Cerrar jornada'), findsNothing);
    await _captura(tester, 'barra-cerrar-jornada');
    tester.view.physicalSize = const Size(1180, 820);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Vender'), findsOneWidget);
    final riel = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(((riel.destinations.last.label as Text).data), 'Jornada');
    expect(tester.takeException(), isNull);
  });

  testWidgets('cerrar sesión pide confirmación', (tester) async {
    final sesion = _sesion(_ApiPrueba());
    await _montar(tester, const Inicio(), sesion: sesion);
    await tester.tap(find.byTooltip('Mi cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AlertDialog, '¿Está seguro de que quiere cerrar sesión?'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)).first);
    await tester.pumpAndSettle();
    expect(sesion.estado, EstadoSesion.dentro);
  });

  testWidgets('almacén cabe en la pantalla sin desplazarse', (tester) async {
    await _montar(tester, const Inicio());
    await tester.tap(find.text('Almacén').last);
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.descendant(of: find.byType(PestanaAlmacen), matching: find.byType(Scrollable)).first);
    expect(scroll.position.maxScrollExtent, 0);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 700), const Size(844, 390)]) {
    testWidgets('login accesible a $size con texto grande', (tester) async {
      await _montar(tester, const PantallaLogin(), size: size, escala: 2, sinMovimiento: true);
      await tester.ensureVisible(find.text('Ingresar'));
      await tester.tap(find.text('Ingresar'));
      await tester.pumpAndSettle();
      expect(find.text('Ingrese su usuario'), findsOneWidget);
      expect(find.text('Ingrese su contraseña'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('recuperar contraseña: del ingreso al aviso de revisar el correo y volver', (tester) async {
    final api = _ApiPrueba()..errorRecuperar = ApiError(429, 'DEMASIADOS_INTENTOS', 'Espere unos minutos');
    await _montar(tester, const PantallaLogin(), sesion: Sesion(api));
    await tester.enterText(find.widgetWithText(TextFormField, 'Usuario'), ' ana ');
    await tester.tap(find.text('¿Olvidó su contraseña?'));
    await tester.pumpAndSettle();
    expect(find.text('ana'), findsOneWidget);
    await _captura(tester, 'recuperar-password');

    // Sin datos no se llama al servidor
    await tester.enterText(find.byType(TextField), '  ');
    await tester.tap(find.text('Enviar enlace'));
    await tester.pumpAndSettle();
    expect(find.text('Ingrese su usuario o correo'), findsOneWidget);
    expect(api.recuperaciones, isEmpty);

    // Un error se muestra y permite reintentar con lo ya escrito
    await tester.enterText(find.byType(TextField), ' ana@correo.test ');
    await tester.tap(find.text('Enviar enlace'));
    await tester.pumpAndSettle();
    expect(find.text('Espere unos minutos'), findsOneWidget);
    api.errorRecuperar = null;
    await tester.tap(find.text('Enviar enlace'));
    await tester.pumpAndSettle();
    expect(find.text('Revise su correo'), findsOneWidget);
    expect(api.recuperaciones, List.filled(2, {'identificador': 'ana@correo.test'}));
    await _captura(tester, 'recuperar-password-enviado');

    await tester.tap(find.text('Volver al ingreso'));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenido'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 700), const Size(844, 390)]) {
    testWidgets('recuperar contraseña cabe en $size con texto grande', (tester) async {
      await _montar(
        tester,
        const PantallaRecuperarPassword(identificador: 'ana'),
        size: size,
        escala: 2,
        sinMovimiento: true,
        sesion: Sesion(_ApiPrueba()),
      );
      await tester.ensureVisible(find.text('Enviar enlace'));
      await tester.tap(find.text('Enviar enlace'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Volver al ingreso'));
      expect(find.text('Revise su correo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('almacén legible en móvil pequeño y movimiento reducido', (tester) async {
    await _montar(tester, const Inicio(), size: const Size(320, 740), escala: 2, sinMovimiento: true);
    await tester.tap(find.text('Almacén').last);
    await tester.pumpAndSettle();
    await _captura(tester, 'almacen-texto-grande');
    expect(tester.takeException(), isNull);
  });

  testWidgets('cantidad y datos largos caben sin cambiar sus límites', (tester) async {
    final cantidades = <String, int>{};
    await _montar(
      tester,
      Scaffold(
        appBar: AppBar(title: const Text('Productos')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListaCantidades(
              opciones: const [OpcionProducto(id: 'aceite', nombre: 'Aceite de soya, presentación familiar', disponible: 2)],
              cantidades: cantidades,
            ),
            const SizedBox(height: 16),
            const Bloque(child: Dato('Total de productos y reparto', 'Bs 1.234.567,89', fuerte: true)),
          ],
        ),
      ),
      size: const Size(320, 740),
      escala: 2,
    );
    await tester.tap(find.byTooltip('Aumentar cantidad'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Aumentar cantidad'));
    await tester.pumpAndSettle();
    expect(cantidades['aceite'], 2);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add)).onPressed, isNull);
    await _captura(tester, 'cantidades-texto-grande');
    expect(tester.takeException(), isNull);
  });

  testWidgets('cambio de contraseña conserva validaciones y ancho de lectura', (tester) async {
    await _montar(tester, const PantallaCambiarPassword(), size: const Size(1024, 768));
    await _captura(tester, 'password-amplio');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Ingrese la contraseña actual'), findsOneWidget);
    expect(find.text('Al menos 8 caracteres'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
