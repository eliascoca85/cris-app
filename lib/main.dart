import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'api/cliente_api.dart';
import 'api/sesion.dart';
import 'pantallas/cambiar_password.dart';
import 'pantallas/inicio.dart';
import 'pantallas/login.dart';
import 'pantallas/sin_conexion.dart';
import 'tema.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => Sesion(ClienteApi())..iniciar(),
      child: const CrisoyApp(),
    ),
  );
}

class CrisoyApp extends StatelessWidget {
  const CrisoyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CRISOY',
      debugShowCheckedModeBanner: false,
      theme: temaCrisoy(),
      locale: const Locale('es', 'BO'),
      supportedLocales: const [Locale('es', 'BO'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const _Raiz(),
    );
  }
}

/// Decide la pantalla según el estado de la sesión.
class _Raiz extends StatelessWidget {
  const _Raiz();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Sesion>();
    return switch (s.estado) {
      EstadoSesion.cargando => const Scaffold(body: Center(child: CircularProgressIndicator())),
      EstadoSesion.fuera => const PantallaLogin(),
      EstadoSesion.sinConexion => const PantallaSinConexion(),
      EstadoSesion.dentro when s.usuario!.debeCambiarPassword => const PantallaCambiarPassword(obligatorio: true),
      EstadoSesion.dentro => Inicio(key: ValueKey(s.usuario!.id)),
    };
  }
}
