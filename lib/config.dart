/// Dirección del backend CRISOY (Next.js en Vercel), sin barra final.
///
/// Por defecto, producción. Para apuntar a otro servidor (p. ej. `next dev` local):
///   `flutter run --dart-define=API_URL=http://192.168.0.10:3000`
const String apiUrl = String.fromEnvironment('API_URL', defaultValue: 'https://crisoy-web.vercel.app');

bool get apiConfigurada => apiUrl.isNotEmpty;
