import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart' show authProvider;

final cuentaActualProvider = Provider<String>((ref) {
  final id = ref.watch(authProvider.select((s) => s.user?['id']));
  final texto = id?.toString().trim() ?? '';
  return texto.isEmpty ? 'local' : texto;
});
