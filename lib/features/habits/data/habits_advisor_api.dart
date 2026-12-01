import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/api_service.dart';
import '../domain/habit_advisor_message.dart';

class HabitsAdvisorException implements Exception {
  const HabitsAdvisorException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Transporte independiente de la sesión de la cuenta y del CRUD de hábitos.
class HabitsAdvisorApi {
  HabitsAdvisorApi(this._client, {String? baseUrl})
    : _baseUrl =
          baseUrl ??
          (const String.fromEnvironment('HABITS_ADVISOR_BASE_URL').isNotEmpty
              ? const String.fromEnvironment('HABITS_ADVISOR_BASE_URL')
              : ApiService.baseUrl);

  static const maxQuestionLength = 800;
  static const maxHistoryMessages = 6;
  final http.Client _client;
  final String _baseUrl;

  Future<HabitAdvisorMessage> ask({
    required String question,
    List<HabitAdvisorMessage> history = const [],
  }) async {
    final trimmed = question.trim();
    if (trimmed.isEmpty || trimmed.length > maxQuestionLength) {
      throw const HabitsAdvisorException(
        'Escribe una pregunta de hasta 800 caracteres.',
      );
    }
    final start = history.length > maxHistoryMessages
        ? history.length - maxHistoryMessages
        : 0;
    try {
      final response = await _client
          .post(
            Uri.parse(
              '${_baseUrl.replaceFirst(RegExp(r'/+$'), '')}/habits/advisor',
            ),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'question': trimmed,
              'history': history.skip(start).map((m) => m.toMap()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 404) {
        throw const HabitsAdvisorException(
          'El asesor de hábitos aún no está disponible en este servidor.',
        );
      }
      if (response.statusCode == 429 || response.statusCode == 503) {
        throw const HabitsAdvisorException(
          'El asesor está ocupado. Espera un momento y reintenta.',
        );
      }
      if (response.statusCode != 200) {
        throw const HabitsAdvisorException(
          'No se pudo consultar al asesor. Intenta de nuevo.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> ||
          decoded['reply'] is! String ||
          (decoded['reply'] as String).trim().isEmpty ||
          (decoded['reply'] as String).length > 1200 ||
          !{
            'openrouter_habits',
            'habits_local_guidance',
            'habits_scope_redirect',
          }.contains(decoded['source'])) {
        throw const HabitsAdvisorException('Respuesta del asesor inválida.');
      }
      return HabitAdvisorMessage(
        role: HabitAdvisorRole.assistant,
        content: (decoded['reply'] as String).trim(),
        isFallback: decoded['source'] == 'habits_local_guidance',
        fallbackReason: decoded['source'] != 'habits_local_guidance'
            ? null
            : decoded['fallback_reason'] == 'not_configured'
            ? HabitAdvisorFallbackReason.notConfigured
            : HabitAdvisorFallbackReason.providerUnavailable,
      );
    } on TimeoutException {
      throw const HabitsAdvisorException(
        'El asesor tardó demasiado. Puedes reintentar tu pregunta.',
      );
    } on http.ClientException {
      throw const HabitsAdvisorException(
        'No se pudo conectar con el asesor. Revisa tu conexión.',
      );
    } on FormatException {
      throw const HabitsAdvisorException('Respuesta del asesor inválida.');
    }
  }
}
