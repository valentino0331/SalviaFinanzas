class Suscripcion {
  const Suscripcion({
    required this.id,
    required this.app,
    required this.plan,
    required this.monto,
    required this.dia,
    required this.ultimoMes,
    required this.colorValue,
  });

  final String id;
  final String app;
  final String plan;
  final double monto;
  final int dia;
  final int ultimoMes;
  final int colorValue;

  String get detalle => '$app · $plan';

  Suscripcion conUltimoMes(int mes) => Suscripcion(
        id: id,
        app: app,
        plan: plan,
        monto: monto,
        dia: dia,
        ultimoMes: mes,
        colorValue: colorValue,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'app': app,
        'plan': plan,
        'monto': monto,
        'dia': dia,
        'ultimoMes': ultimoMes,
        'color': colorValue,
      };

  factory Suscripcion.fromMap(Map<String, dynamic> map) => Suscripcion(
        id: map['id'] as String,
        app: map['app'] as String,
        plan: map['plan'] as String,
        monto: (map['monto'] as num).toDouble(),
        dia: (map['dia'] as num).toInt(),
        ultimoMes: (map['ultimoMes'] as num).toInt(),
        colorValue: (map['color'] as num).toInt(),
      );
}
