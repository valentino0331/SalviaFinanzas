class PlanApp {
  const PlanApp(this.nombre, this.precio);

  final String nombre;
  final double? precio;
}

class AppCatalogo {
  const AppCatalogo(this.nombre, this.tipo, this.colorValue, this.planes);

  final String nombre;
  final String tipo;
  final int colorValue;
  final List<PlanApp> planes;

  String get iniciales {
    final partes = nombre.split(RegExp(r'[\s+]+')).where((p) => p.isNotEmpty).toList();
    if (partes.length >= 2) return (partes[0][0] + partes[1][0]).toUpperCase();
    return nombre.substring(0, nombre.length >= 2 ? 2 : 1).toUpperCase();
  }
}

String _normalizar(String texto) {
  const origen = 'áéíóúüñÁÉÍÓÚÜÑ';
  const destino = 'aeiouunAEIOUUN';
  var salida = texto.toLowerCase();
  for (var i = 0; i < origen.length; i++) {
    salida = salida.replaceAll(origen[i], destino[i]);
  }
  return salida.toLowerCase();
}

List<AppCatalogo> buscarApps(String consulta) {
  final q = _normalizar(consulta.trim());
  if (q.isEmpty) return catalogoApps;
  return catalogoApps
      .where((a) => _normalizar(a.nombre).contains(q) || _normalizar(a.tipo).contains(q))
      .toList();
}

const List<AppCatalogo> catalogoApps = [
  AppCatalogo('Netflix', 'Series y películas', 0xFFE50914, [
    PlanApp('Estándar con anuncios', 24.90),
    PlanApp('Estándar', 44.90),
    PlanApp('Premium', 54.90),
  ]),
  AppCatalogo('Spotify', 'Música', 0xFF1DB954, [
    PlanApp('Individual', 21.90),
    PlanApp('Duo', 27.90),
    PlanApp('Familiar', 33.90),
    PlanApp('Estudiante', 11.90),
  ]),
  AppCatalogo('Disney+', 'Series y películas', 0xFF113CCF, [
    PlanApp('Estándar con anuncios', 17.90),
    PlanApp('Premium', 39.90),
  ]),
  AppCatalogo('Max', 'Series y películas', 0xFF5822B4, [
    PlanApp('Básico con anuncios', 19.90),
    PlanApp('Estándar', 29.90),
    PlanApp('Premium', 39.90),
  ]),
  AppCatalogo('Prime Video', 'Series y películas', 0xFF00A8E1, [
    PlanApp('Mensual', 11.90),
    PlanApp('Amazon Prime', 16.90),
  ]),
  AppCatalogo('Paramount+', 'Series y películas', 0xFF0064FF, [
    PlanApp('Esencial', 14.90),
    PlanApp('Premium', 22.90),
  ]),
  AppCatalogo('YouTube Premium', 'Video y música', 0xFFFF0000, [
    PlanApp('Individual', 24.90),
    PlanApp('Familiar', 39.90),
    PlanApp('Estudiante', 13.90),
  ]),
  AppCatalogo('Apple Music', 'Música', 0xFFFA243C, [
    PlanApp('Individual', 16.90),
    PlanApp('Familiar', 25.90),
    PlanApp('Estudiante', 8.90),
  ]),
  AppCatalogo('Apple TV+', 'Series y películas', 0xFF1D1D1F, [
    PlanApp('Mensual', 24.90),
  ]),
  AppCatalogo('Crunchyroll', 'Anime', 0xFFF47521, [
    PlanApp('Fan', 17.90),
    PlanApp('Mega Fan', 22.90),
    PlanApp('Ultimate Fan', 33.90),
  ]),
  AppCatalogo('Deezer', 'Música', 0xFFA238FF, [
    PlanApp('Premium', 17.90),
    PlanApp('Familiar', 27.90),
  ]),
  AppCatalogo('Claro video', 'Series y películas', 0xFFDA291C, [
    PlanApp('Mensual', 14.90),
  ]),
  AppCatalogo('Free Fire', 'Juego', 0xFFFF8A00, [
    PlanApp('Tarjeta Booyah Semanal', 6.50),
    PlanApp('Tarjeta Booyah Mensual', 22.00),
    PlanApp('Pase Élite', 12.00),
  ]),
  AppCatalogo('Roblox', 'Juego', 0xFF3A3A3A, [
    PlanApp('Premium 450', 19.00),
    PlanApp('Premium 1000', 39.00),
    PlanApp('Premium 2200', 79.00),
  ]),
  AppCatalogo('Fortnite Crew', 'Juego', 0xFF7A3CF0, [
    PlanApp('Crew Mensual', 42.00),
  ]),
  AppCatalogo('Xbox Game Pass', 'Juego', 0xFF107C10, [
    PlanApp('Essential', 35.00),
    PlanApp('Premium', 55.00),
    PlanApp('Ultimate', 75.00),
  ]),
  AppCatalogo('PlayStation Plus', 'Juego', 0xFF0070D1, [
    PlanApp('Essential', 30.00),
    PlanApp('Extra', 45.00),
    PlanApp('Premium', 55.00),
  ]),
  AppCatalogo('Nintendo Switch Online', 'Juego', 0xFFE60012, [
    PlanApp('Individual 1 mes', 12.00),
    PlanApp('Individual + Paquete de expansión', 30.00),
  ]),
  AppCatalogo('Discord Nitro', 'Comunidad', 0xFF5865F2, [
    PlanApp('Nitro Basic', 11.00),
    PlanApp('Nitro', 33.00),
  ]),
  AppCatalogo('Mobile Legends', 'Juego', 0xFF1F6FEB, [
    PlanApp('Pase Semanal de Diamantes', 7.00),
    PlanApp('Pase Mensual Twilight', 22.00),
  ]),
  AppCatalogo('iCloud+', 'Almacenamiento', 0xFF3693F3, [
    PlanApp('50 GB', 4.90),
    PlanApp('200 GB', 14.90),
    PlanApp('2 TB', 49.90),
  ]),
  AppCatalogo('Google One', 'Almacenamiento', 0xFF4285F4, [
    PlanApp('100 GB', 7.90),
    PlanApp('200 GB', 11.90),
    PlanApp('2 TB', 39.90),
  ]),
  AppCatalogo('Microsoft 365', 'Oficina', 0xFFD83B01, [
    PlanApp('Personal', 29.90),
    PlanApp('Familiar', 39.90),
  ]),
  AppCatalogo('Canva Pro', 'Diseño', 0xFF00C4CC, [
    PlanApp('Pro', 49.90),
    PlanApp('Equipos', null),
  ]),
  AppCatalogo('ChatGPT Plus', 'Herramientas', 0xFF10A37F, [
    PlanApp('Plus', 75.00),
    PlanApp('Pro', null),
  ]),
  AppCatalogo('Duolingo', 'Idiomas', 0xFF58CC02, [
    PlanApp('Super', 29.90),
    PlanApp('Familiar', 39.90),
  ]),
  AppCatalogo('LinkedIn Premium', 'Trabajo', 0xFF0A66C2, [
    PlanApp('Career', null),
    PlanApp('Business', null),
  ]),
  AppCatalogo('Adobe Creative Cloud', 'Diseño', 0xFFDA1F26, [
    PlanApp('Fotografía', null),
    PlanApp('Una app', null),
    PlanApp('Todas las apps', null),
  ]),
  AppCatalogo('Dropbox', 'Almacenamiento', 0xFF0061FF, [
    PlanApp('Plus', null),
    PlanApp('Essentials', null),
  ]),
  AppCatalogo('Twitch', 'Streaming', 0xFF9146FF, [
    PlanApp('Suscripción Nivel 1', 20.00),
    PlanApp('Suscripción Nivel 2', 40.00),
    PlanApp('Suscripción Nivel 3', 100.00),
  ]),
];
