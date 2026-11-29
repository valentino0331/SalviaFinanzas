import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../data/habits_advisor_api.dart';
import '../../domain/habit_advisor_message.dart';

class HabitAdvisorFloatingButton extends StatelessWidget {
  const HabitAdvisorFloatingButton({super.key});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'habits-advisor-chat',
      tooltip: 'Asesor de hábitos',
      backgroundColor: const Color(0xFF285038),
      foregroundColor: Colors.white,
      onPressed: () => showHabitAdvisorSheet(context),
      child: const Icon(Icons.chat_bubble_outline),
    );
  }
}

Future<void> showHabitAdvisorSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFFF3F6F3),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: const FractionallySizedBox(
        heightFactor: 0.9,
        child: HabitAdvisorSheet(),
      ),
    ),
  );
}

/// Cada apertura crea un estado nuevo. Cerrar la hoja destruye los mensajes.
class HabitAdvisorSheet extends StatefulWidget {
  const HabitAdvisorSheet({super.key, this.api});

  final HabitsAdvisorApi? api;

  @override
  State<HabitAdvisorSheet> createState() => _HabitAdvisorSheetState();
}

class _HabitAdvisorSheetState extends State<HabitAdvisorSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <HabitAdvisorMessage>[];
  http.Client? _client;
  late final HabitsAdvisorApi _api;
  String? _pendingQuestion;
  String? _error;

  static const _suggestions = [
    '¿Cómo empiezo un hábito?',
    '¿Qué hago si rompí mi racha?',
    '¿Y si tengo poco tiempo para mi rutina?',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.api case final api?) {
      _api = api;
    } else {
      _client = http.Client();
      _api = HabitsAdvisorApi(_client!);
    }
  }

  @override
  void dispose() {
    _client?.close();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    if (_pendingQuestion != null) return;
    final question = _input.text.trim();
    if (question.isEmpty) return;
    setState(() {
      _pendingQuestion = question;
      _error = null;
    });
    _scrollToEnd();
    try {
      final answer = await _api.ask(
        question: question,
        history: List.of(_messages),
      );
      if (!mounted) return;
      setState(() {
        _messages.addAll([
          HabitAdvisorMessage(role: HabitAdvisorRole.user, content: question),
          answer,
        ]);
        _pendingQuestion = null;
        _input.clear();
      });
      _scrollToEnd();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pendingQuestion = null;
        _error = error is HabitsAdvisorException
            ? error.message
            : 'No se pudo consultar al asesor. Intenta de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _pendingQuestion != null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Asesor de hábitos',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar y borrar conversación',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'El chat se borra al cerrarlo. Si hay IA disponible, tus '
                  'mensajes se envían a OpenRouter. Evita datos personales. '
                  'El asesor no consulta tu cuenta ni modifica hábitos o puntos.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF526E5D)),
                ),
              ),
              if (_messages.isEmpty && !busy) ...[
                const Text(
                  '¿Qué te gustaría mejorar de tu rutina?',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final question in _suggestions)
                      ActionChip(
                        label: Text(question),
                        onPressed: () {
                          _input.text = question;
                          _send();
                        },
                      ),
                  ],
                ),
              ],
              for (final message in _messages) _MessageBubble(message: message),
              if (_pendingQuestion case final question?) ...[
                _MessageBubble(
                  message: HabitAdvisorMessage(
                    role: HabitAdvisorRole.user,
                    content: question,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Text('Preparando una orientación…'),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    error,
                    style: const TextStyle(color: Color(0xFFB3261E)),
                  ),
                ),
                TextButton(onPressed: _send, child: const Text('Reintentar')),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  enabled: !busy,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: HabitsAdvisorApi.maxQuestionLength,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(
                    labelText: 'Pregunta sobre hábitos',
                    hintText: 'Por ejemplo: ¿cómo mantengo mi rutina?',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Enviar pregunta',
                onPressed: busy ? null : _send,
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final HabitAdvisorMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == HabitAdvisorRole.user;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFFDCEEDC) : Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isUser ? 'Tú' : 'Asesor',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(message.content),
            if (message.isFallback) ...[
              const SizedBox(height: 8),
              Text(
                message.fallbackReason ==
                        HabitAdvisorFallbackReason.notConfigured
                    ? 'Guía general sin IA. La conexión con IA aún no está configurada.'
                    : 'Guía general sin IA. OpenRouter no está disponible.',
                style: const TextStyle(fontSize: 11, color: Color(0xFF526E5D)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
