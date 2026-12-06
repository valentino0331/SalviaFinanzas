enum HabitAdvisorRole { user, assistant }

enum HabitAdvisorFallbackReason { notConfigured, providerUnavailable }

/// Mensaje temporal. No se guarda en preferencias ni en la base de datos.
class HabitAdvisorMessage {
  const HabitAdvisorMessage({
    required this.role,
    required this.content,
    this.isFallback = false,
    this.fallbackReason,
  });

  final HabitAdvisorRole role;
  final String content;
  final bool isFallback;
  final HabitAdvisorFallbackReason? fallbackReason;

  Map<String, String> toMap() => {'role': role.name, 'content': content};
}
