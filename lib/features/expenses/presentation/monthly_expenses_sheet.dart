import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/app_theme.dart';
import '../../../core/formatters.dart';
import '../application/gestor_suscripciones.dart';
import '../domain/expense_validators.dart';
import '../domain/subscription_catalog.dart';
import '../domain/suscripcion.dart';

Future<void> showGastosMensuales(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _GastosMensualesSheet(),
  );
}

Future<void> showCancelarPlan(BuildContext context, WidgetRef ref, String id, String nombre) async {
  final confirmado = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text('¿Cancelar este plan?',
          style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w800)),
      content: Text(nombre, style: GoogleFonts.outfit(color: AppColors.textMuted)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text('Volver',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w600, color: AppColors.textMuted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text('Cancelar plan',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w800, color: AppColors.danger)),
        ),
      ],
    ),
  );
  if (confirmado != true) return;
  await ref.read(suscripcionesProvider.notifier).cancelar(id);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Plan cancelado · $nombre'), behavior: SnackBarBehavior.floating),
  );
}

InputDecoration _decoration({required String label, String? hint, String? prefix}) {
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixText: prefix,
    filled: true,
    fillColor: AppColors.background.withValues(alpha: 0.55),
    enabledBorder: border(AppColors.border),
    focusedBorder: border(AppColors.brandGreen, 1.6),
    errorBorder: border(AppColors.danger),
    focusedErrorBorder: border(AppColors.danger, 1.6),
    labelStyle: GoogleFonts.outfit(color: AppColors.textMuted),
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.texto, required this.color, this.size = 44});

  final String texto;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Text(
        texto,
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}

class _Grip extends StatelessWidget {
  const _Grip();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 42,
        height: 4,
        margin: const EdgeInsets.only(top: 10, bottom: 14),
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _GastosMensualesSheet extends ConsumerWidget {
  const _GastosMensualesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(suscripcionesProvider);
    final total = ref.watch(totalMensualSuscripcionesProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, controller) => Column(
        children: [
          const _Grip(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Gastos mensuales',
                          style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.w800)),
                      Text(
                        '${lista.length} ${lista.length == 1 ? 'plan activo' : 'planes activos'} · S/ ${formatMoney(total)} al mes',
                        style: GoogleFonts.outfit(fontSize: 12.5, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _abrir(context, const _SelectorApps()),
                    icon: const Icon(Icons.search_rounded, size: 20),
                    label: Text('Buscar app',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.actionGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _abrir(context, const _CrearGastoMensual()),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: Text('Crear gasto mensual',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.brandGreen,
                      side: const BorderSide(color: AppColors.brandGreen),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: lista.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        'Aún no tienes gastos mensuales.\nBusca una app o crea uno propio.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(color: AppColors.textMuted, height: 1.4),
                      ),
                    ),
                  )
                : ListView.separated(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: lista.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _FilaSuscripcion(suscripcion: lista[i]),
                  ),
          ),
        ],
      ),
    );
  }

  void _abrir(BuildContext context, Widget hoja) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => hoja,
    );
  }
}

class _FilaSuscripcion extends ConsumerWidget {
  const _FilaSuscripcion({required this.suscripcion});

  final Suscripcion suscripcion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = suscripcion;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _Avatar(texto: _iniciales(s.app), color: Color(s.colorValue)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.app,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(fontSize: 14.5, fontWeight: FontWeight.w800)),
                Text(s.plan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(fontSize: 12, color: AppColors.textMuted)),
                Text('Se cobra el día ${s.dia}',
                    style: GoogleFonts.outfit(fontSize: 11.5, color: AppColors.textMuted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('S/ ${formatMoney(s.monto)}',
                  style: GoogleFonts.outfit(fontSize: 14.5, fontWeight: FontWeight.w800)),
              Text('por mes',
                  style: GoogleFonts.outfit(fontSize: 11, color: AppColors.textMuted)),
              GestureDetector(
                onTap: () => showCancelarPlan(context, ref, s.id, s.detalle),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Cancelar plan',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.danger,
                      )),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _iniciales(String nombre) {
  final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (partes.isEmpty) return '?';
  if (partes.length >= 2) return (partes[0][0] + partes[1][0]).toUpperCase();
  return nombre.trim().substring(0, nombre.trim().length >= 2 ? 2 : 1).toUpperCase();
}

class _SelectorApps extends ConsumerStatefulWidget {
  const _SelectorApps();

  @override
  ConsumerState<_SelectorApps> createState() => _SelectorAppsState();
}

class _SelectorAppsState extends ConsumerState<_SelectorApps> {
  final _busquedaCtrl = TextEditingController();
  final _montoCtrl = TextEditingController();
  final _diaCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  AppCatalogo? _app;
  PlanApp? _plan;
  bool _guardando = false;

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    _montoCtrl.dispose();
    _diaCtrl.dispose();
    super.dispose();
  }

  void _elegirPlan(PlanApp plan) {
    setState(() {
      _plan = plan;
      _montoCtrl.text = plan.precio == null ? '' : plan.precio!.toStringAsFixed(2);
    });
  }

  Future<void> _activar() async {
    if (!_formKey.currentState!.validate() || _app == null || _plan == null) return;
    setState(() => _guardando = true);
    final app = _app!;
    final plan = _plan!;
    final monto = ExpenseValidators.parseAmount(_montoCtrl.text);
    final dia = int.parse(_diaCtrl.text.trim());
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await ref.read(suscripcionesProvider.notifier).crear(
          app: app.nombre,
          plan: plan.nombre,
          monto: monto,
          dia: dia,
          colorValue: app.colorValue,
        );
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${app.nombre} · ${plan.nombre} activado, se cobra el día $dia'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resultados = buscarApps(_busquedaCtrl.text);
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.85,
        child: Column(
          children: [
            const _Grip(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  if (_app != null)
                    IconButton(
                      onPressed: () => setState(() {
                        if (_plan != null) {
                          _plan = null;
                        } else {
                          _app = null;
                        }
                      }),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  Expanded(
                    child: Text(
                      _app == null ? 'Elige tu app' : _app!.nombre,
                      style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _app == null
                  ? _buscador(resultados)
                  : _plan == null
                      ? _planes(_app!)
                      : _confirmacion(_app!, _plan!),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buscador(List<AppCatalogo> resultados) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _busquedaCtrl,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w600),
            decoration: _decoration(label: 'Buscar', hint: 'Spotify, Netflix, Roblox…')
                .copyWith(prefixIcon: const Icon(Icons.search_rounded)),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: resultados.isEmpty
              ? Center(
                  child: Text('No encontramos esa app',
                      style: GoogleFonts.outfit(color: AppColors.textMuted)),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: resultados.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final app = resultados[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        FocusScope.of(context).unfocus();
                        setState(() => _app = app);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            _Avatar(texto: app.iniciales, color: Color(app.colorValue)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(app.nombre,
                                      style: GoogleFonts.outfit(
                                          fontSize: 14.5, fontWeight: FontWeight.w800)),
                                  Text('${app.tipo} · ${app.planes.length} planes',
                                      style: GoogleFonts.outfit(
                                          fontSize: 12, color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _planes(AppCatalogo app) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text('Elige tu plan',
            style: GoogleFonts.outfit(fontSize: 13, color: AppColors.textMuted)),
        const SizedBox(height: 10),
        for (final plan in app.planes)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _elegirPlan(plan),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(plan.nombre,
                          style: GoogleFonts.outfit(fontSize: 14.5, fontWeight: FontWeight.w700)),
                    ),
                    Text(
                      plan.precio == null ? 'Ingresa el monto' : 'S/ ${formatMoney(plan.precio!)}',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: plan.precio == null ? AppColors.textMuted : AppColors.brandGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 4),
        Text('Los precios son referenciales y pueden variar.',
            style: GoogleFonts.outfit(fontSize: 11.5, color: AppColors.textMuted)),
      ],
    );
  }

  Widget _confirmacion(AppCatalogo app, PlanApp plan) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Avatar(texto: app.iniciales, color: Color(app.colorValue), size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(app.nombre,
                          style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w800)),
                      Text(plan.nombre,
                          style: GoogleFonts.outfit(fontSize: 13, color: AppColors.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _montoCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d{0,5}([.,]\d{0,2})?')),
              ],
              validator: ExpenseValidators.validateAmount,
              style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.w800),
              decoration: _decoration(label: 'Monto por mes', prefix: 'S/ '),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _diaCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              validator: _validarDia,
              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w700),
              decoration: _decoration(label: 'Día de cobro', hint: 'Del 1 al 31'),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _guardando ? null : _activar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.actionGreen,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text('Activar plan',
                    style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String? _validarDia(String? raw) {
  final valor = int.tryParse((raw ?? '').trim());
  if (valor == null) return 'Ingresa el día de cobro';
  if (valor < 1 || valor > 31) return 'El día debe estar entre 1 y 31';
  return null;
}

class _CrearGastoMensual extends ConsumerStatefulWidget {
  const _CrearGastoMensual();

  @override
  ConsumerState<_CrearGastoMensual> createState() => _CrearGastoMensualState();
}

class _CrearGastoMensualState extends ConsumerState<_CrearGastoMensual> {
  final _formKey = GlobalKey<FormState>();
  final _appCtrl = TextEditingController();
  final _planCtrl = TextEditingController();
  final _montoCtrl = TextEditingController();
  final _diaCtrl = TextEditingController();
  bool _guardando = false;

  @override
  void dispose() {
    _appCtrl.dispose();
    _planCtrl.dispose();
    _montoCtrl.dispose();
    _diaCtrl.dispose();
    super.dispose();
  }

  String? _validarTexto(String? raw, String nombre) {
    final texto = (raw ?? '').trim();
    if (texto.length < 2) return 'Escribe el $nombre';
    if (texto.length > 25) return 'Máximo 25 caracteres';
    return null;
  }

  Future<void> _crear() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _guardando = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final app = _appCtrl.text.trim();
    final dia = int.parse(_diaCtrl.text.trim());
    await ref.read(suscripcionesProvider.notifier).crear(
          app: app,
          plan: _planCtrl.text.trim(),
          monto: ExpenseValidators.parseAmount(_montoCtrl.text),
          dia: dia,
          colorValue: 0xFF2B5A17,
        );
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text('$app creado, se cobra el día $dia'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Grip(),
              Text('Crear gasto mensual',
                  style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              TextFormField(
                controller: _appCtrl,
                textCapitalization: TextCapitalization.words,
                validator: (v) => _validarTexto(v, 'nombre de la app'),
                style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w600),
                decoration: _decoration(label: 'Nombre de la app'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _planCtrl,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) => _validarTexto(v, 'nombre del plan'),
                style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w600),
                decoration: _decoration(label: 'Nombre del plan'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _montoCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d{0,5}([.,]\d{0,2})?')),
                ],
                validator: ExpenseValidators.validateAmount,
                style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.w800),
                decoration: _decoration(label: 'Cuánto por mes', prefix: 'S/ '),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _diaCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                validator: _validarDia,
                style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w700),
                decoration: _decoration(label: 'Fecha de cobro (día)', hint: 'Del 1 al 31'),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _guardando ? null : _crear,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.actionGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text('Crear gasto mensual',
                      style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
