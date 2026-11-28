import 'dart:io';

import 'package:cris_app/api/cliente_api.dart';
import 'package:cris_app/api/sesion.dart';
import 'package:cris_app/pantallas/login.dart';
import 'package:cris_app/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _BindingVisual extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

/// Renderiza PantallaLogin a PNG (golden) con Roboto real, para revisión
/// visual offline. Ejecutar con: flutter test --update-goldens test/login_visual_test.dart
void main() {
  _BindingVisual();
  Future<void> cargarRoboto() async {
    final raiz = Platform.environment['FLUTTER_ROOT']!;
    final dir = '$raiz/bin/cache/artifacts/material_fonts';
    final loader = FontLoader('Roboto');
    for (final archivo in [
      'Roboto-Regular.ttf',
      'Roboto-Medium.ttf',
      'Roboto-Bold.ttf',
      'Roboto-Black.ttf',
    ]) {
      final bytes = File('$dir/$archivo').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
    final iconos = FontLoader('MaterialIcons');
    final bytes = File('$dir/MaterialIcons-Regular.otf').readAsBytesSync();
    iconos.addFont(Future.value(ByteData.view(bytes.buffer)));
    await iconos.load();
  }

  Future<void> capturar(WidgetTester tester, Size tamano, String salida) async {
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider<Sesion>(
        create: (_) => Sesion(ClienteApi()),
        child: MaterialApp(theme: temaCrisoy(), home: const PantallaLogin()),
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/logo.webp'),
        tester.element(find.byType(PantallaLogin)),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(find.byType(PantallaLogin), matchesGoldenFile(salida));
  }

  setUpAll(cargarRoboto);

  testWidgets('login — viewport móvil', (tester) async {
    await capturar(tester, const Size(412, 915), '../.impeccable/review/movil.png');
  });

  testWidgets('login — viewport escritorio', (tester) async {
    await capturar(tester, const Size(1000, 880), '../.impeccable/review/escritorio.png');
  });
}
