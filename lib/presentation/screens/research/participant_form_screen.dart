import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/constants/research_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/research/guard_profile.dart';
import '../../../domain/entities/research/participant.dart';
import '../../providers/research_provider.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/gradient_button.dart';
import '../../widgets/foundation/section_header.dart';
import '../../widgets/research/guard_avatar.dart';
import 'study_admin_screen.dart';
import '../../widgets/foundation/ambient_backdrop.dart';

/// Registro del participante antes de abrir el turno.
///
/// Es la puerta del protocolo: mientras no haya un guardia identificado, la app
/// no deja llegar al control térmico. La razón no es burocrática — una serie de
/// temperaturas sin dueño no se puede cruzar con ninguna encuesta, y en una
/// muestra de ocho personas perder una noche es perder el 12,5% del estudio.
///
/// La fecha y la hora se capturan con los selectores del sistema y no con
/// teclado: son tres toques en lugar de diez pulsaciones a oscuras, y no admiten
/// un `31/02` ni un `25:00`.
class ParticipantFormScreen extends StatefulWidget {
  const ParticipantFormScreen({super.key, this.guard});

  /// Guardia ya elegido en [GuardPickerScreen].
  ///
  /// Cuando llega, el formulario no vuelve a pedir el nombre: lo enseña en una
  /// tarjeta de confirmación y sólo pregunta lo que cambia cada noche —fecha,
  /// hora y consentimiento—. Pedir de nuevo un dato que la app ya tiene es la
  /// forma más rápida de que alguien lo teclee distinto y acabe con dos fichas
  /// del mismo guardia.
  final GuardProfile? guard;

  @override
  State<ParticipantFormScreen> createState() => _ParticipantFormScreenState();
}

class _ParticipantFormScreenState extends State<ParticipantFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  late DateTime _shiftDate;
  late TimeOfDay _shiftStart;
  bool _consentGiven = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _shiftDate = Participant.dateOnly(now);

    // Con un guardia elegido se precarga la hora habitual de su turno, no la
    // hora actual: lo que pide el campo es la hora *declarada* de entrada, y
    // quien registra a las 21:40 un turno que empezó a las 19:00 debe anotar
    // las 19:00. Sin guardia, la hora actual redondeada es la mejor conjetura.
    final habitual = widget.guard?.shift.defaultStart;
    _shiftStart = habitual == null
        ? _roundToQuarter(TimeOfDay.fromDateTime(now))
        : TimeOfDay(hour: habitual.hour, minute: habitual.minute);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Redondea al cuarto de hora más cercano.
  ///
  /// El formulario se llena justo al entrar al turno, así que la hora actual ya
  /// es casi la respuesta correcta; redondeada, en la mayoría de los casos el
  /// guardia no tiene que tocar el selector.
  static TimeOfDay _roundToQuarter(TimeOfDay time) {
    final rounded = (time.minute / 15).round() * 15;
    return rounded == 60
        ? TimeOfDay(hour: (time.hour + 1) % 24, minute: 0)
        : TimeOfDay(hour: time.hour, minute: rounded);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _shiftDate,
      // Ventana acotada al trabajo de campo: no tiene sentido fechar una prueba
      // en 2019 ni en el año que viene, y el rango corto hace el selector más
      // rápido de manejar.
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 1)),
      helpText: 'Fecha de la prueba',
    );
    if (picked != null) setState(() => _shiftDate = Participant.dateOnly(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _shiftStart,
      helpText: 'Hora de inicio del turno',
      // Entrada por reloj: el teclado numérico obliga a mirar la pantalla de
      // frente, y a esta hora el guardia la mira de reojo.
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (picked != null) setState(() => _shiftStart = picked);
  }

  Future<void> _start() async {
    // Con el guardia ya elegido no queda ningún campo de texto que validar; el
    // `Form` estaría vacío y `validate()` devolvería `true` de todas formas,
    // pero saltárselo deja claro que no hay nada que comprobar.
    if (widget.guard == null &&
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (!_consentGiven) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Marca la casilla del consentimiento informado para continuar.',
            ),
          ),
        );
      return;
    }

    setState(() => _submitting = true);
    HapticFeedback.mediumImpact();

    final research = context.read<ResearchProvider>();
    final guard = widget.guard;
    await research.startShift(
      guard: guard,
      Participant(
        code: guard?.code ?? research.suggestedParticipantCode,
        fullName: guard?.fullName ?? _nameController.text.trim(),
        shiftDate: _shiftDate,
        shiftStart: ClockTime(_shiftStart.hour, _shiftStart.minute),
      ),
    );

    if (!mounted) return;

    // El turno ya está abierto y la etapa cambió, así que la pantalla base pasó
    // a ser el control térmico. Este formulario está apilado por encima: si no
    // se retira, el guardia se queda mirando un registro que ya no existe.
    // `popUntil` no hace nada cuando el formulario es la raíz.
    Navigator.of(context).popUntil((route) => route.isFirst);

    setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final research = context.watch<ResearchProvider>();
    final accent = context.colors.brand;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSizing.screenPadding,
        title: const Text('Registro de turno'),
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_shared_outlined),
            tooltip: 'Panel de la investigadora',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const StudyAdminScreen()),
            ),
          ),
          const SizedBox(width: AppSizing.space8),
        ],
      ),
      body: AmbientBackdrop(
        accent: accent,
        showHalo: false,
        child: SafeArea(
          top: false,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSizing.screenPadding,
                AppSizing.space8,
                AppSizing.screenPadding,
                AppSizing.space32,
              ),
              children: [
                _StudyProgressCard(
                  completed: research.completedCount,
                  pending: research.pendingSurveyCount,
                  nextCode: research.suggestedParticipantCode,
                ),

                const SizedBox(height: AppSizing.space24),
                const SectionHeader(title: 'Datos del participante'),

                if (widget.guard != null)
                  _ChosenGuardCard(guard: widget.guard!)
                else
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    style: context.type.bodyLarge,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del guardia',
                      hintText: 'Nombre y apellido',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                    validator: (value) {
                      final name = value?.trim() ?? '';
                      if (name.isEmpty) return 'Escribe el nombre del guardia.';
                      if (name.length < 3) {
                        return 'El nombre es demasiado corto.';
                      }
                      return null;
                    },
                  ),

                // 24 dp entre campos, el mismo hueco que separa las secciones.
                // Con 12 los tres controles se leían como un bloque continuo y
                // el mensaje de validación de uno parecía pertenecer al de
                // abajo.
                const SizedBox(height: AppSizing.space24),

                _PickerField(
                  icon: Icons.event_outlined,
                  label: 'FECHA DE LA PRUEBA',
                  value: _formatDate(_shiftDate),
                  onTap: _pickDate,
                ),

                const SizedBox(height: AppSizing.space24),

                _PickerField(
                  icon: Icons.nights_stay_outlined,
                  label: 'HORA DE INICIO DEL TURNO',
                  value: ClockTime(_shiftStart.hour, _shiftStart.minute)
                      .format(),
                  helper: _shiftHint(_shiftStart),
                  onTap: _pickTime,
                ),

                const SizedBox(height: AppSizing.space24),
                const SectionHeader(title: 'Consentimiento'),

                _ConsentCard(
                  value: _consentGiven,
                  onChanged: (value) => setState(() => _consentGiven = value),
                ),

                const SizedBox(height: AppSizing.space24),

                GradientButton(
                  label: 'INICIAR TURNO',
                  icon: Icons.play_arrow_rounded,
                  isLoading: _submitting,
                  onPressed: _submitting ? null : _start,
                ),

                const SizedBox(height: AppSizing.space12),
                Text(
                  'Al iniciar, ${AppStrings.appName} registra la temperatura de '
                  'la prenda cada '
                  '${ResearchConfig.sampleInterval.inSeconds} segundos hasta '
                  'que finalices el turno.',
                  textAlign: TextAlign.center,
                  style: context.type.bodySmall.copyWith(
                    color: context.colors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// `jueves 18 de septiembre de 2026`, sin depender del locale cargado.
  static String _formatDate(DateTime date) {
    const days = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];
    const months = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    return '${days[date.weekday - 1]} ${date.day} de '
        '${months[date.month - 1]} de ${date.year}';
  }

  /// Aviso suave si la hora declarada no parece de turno nocturno.
  ///
  /// No bloquea: puede haber un turno que arranque a las 17:00. Sólo avisa, que
  /// es lo que corresponde cuando el dato raro puede ser legítimo.
  static String? _shiftHint(TimeOfDay time) {
    final isNight = time.hour >= 18 || time.hour <= 6;
    return isNight
        ? null
        : 'Esta hora no corresponde a un turno nocturno. Revísala si es un '
              'error.';
  }
}

/// Avance del estudio. Le dice a la investigadora cuántos turnos le faltan sin
/// tener que entrar al panel.
class _StudyProgressCard extends StatelessWidget {
  const _StudyProgressCard({
    required this.completed,
    required this.pending,
    required this.nextCode,
  });

  final int completed;
  final int pending;
  final String nextCode;

  @override
  Widget build(BuildContext context) {
    const target = ResearchConfig.participantTarget;
    final ratio = (completed / target).clamp(0.0, 1.0);

    return GlassCard(
      glowColor: context.colors.brand,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'ESTUDIO DE CAMPO',
                  style: context.type.overline,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizing.radiusPill),
                  color: context.colors.brand.withValues(alpha: 0.16),
                  border: Border.all(
                    color: context.colors.brand.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  'Siguiente: $nextCode',
                  style: context.type.pill.copyWith(
                    color: context.colors.brand,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizing.space12),
          Text('$completed de $target turnos', style: context.type.metricMedium),
          const SizedBox(height: AppSizing.space12),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizing.radiusPill),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: context.colors.gaugeTrack,
            ),
          ),
          if (pending > 0) ...[
            const SizedBox(height: AppSizing.space12),
            Row(
              children: [
                Icon(
                  Icons.assignment_late_outlined,
                  size: 18,
                  color: context.colors.warning,
                ),
                const SizedBox(width: AppSizing.space8),
                Expanded(
                  child: Text(
                    pending == 1
                        ? 'Hay 1 turno con la encuesta pendiente.'
                        : 'Hay $pending turnos con la encuesta pendiente.',
                    style: context.type.bodySmall.copyWith(
                      color: context.colors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Confirmación del guardia que se eligió en la lista.
///
/// No es un campo: es un recordatorio de a nombre de quién va a quedar la noche
/// entera de datos. Por eso repite el código y el nombre en grande, y ofrece
/// volver a la lista en el mismo sitio donde estaría el error.
class _ChosenGuardCard extends StatelessWidget {
  const _ChosenGuardCard({required this.guard});

  final GuardProfile guard;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSizing.space16),
      borderRadius: AppSizing.radiusSmall,
      borderColor: context.colors.brand.withValues(alpha: 0.4),
      child: Row(
        children: [
          GuardAvatar(guard: guard),
          const SizedBox(width: AppSizing.space16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('GUARDIA SELECCIONADO', style: context.type.overline),
                const SizedBox(height: AppSizing.space4),
                Text(
                  guard.fullName,
                  style: context.type.cardTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${guard.code} · turno ${guard.shift.label.toLowerCase()}',
                  style: context.type.bodySmall.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Cambiar'),
          ),
        ],
      ),
    );
  }
}

/// Campo que abre un selector del sistema en lugar de aceptar texto.
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.helper,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? helper;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label: $value',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlassCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizing.space16,
                vertical: AppSizing.space16,
              ),
              borderRadius: AppSizing.radiusSmall,
              onTap: onTap,
              child: Row(
                children: [
                  Icon(icon, size: 24, color: context.colors.textSecondary),
                  const SizedBox(width: AppSizing.space16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: context.type.overline),
                        const SizedBox(height: 2),
                        Text(value, style: context.type.bodyLarge),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.edit_calendar_outlined,
                    size: 22,
                    color: context.colors.textMuted,
                  ),
                ],
              ),
            ),
            if (helper != null)
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSizing.space8,
                  left: AppSizing.space4,
                ),
                child: Text(
                  helper!,
                  style: context.type.bodySmall.copyWith(
                    color: context.colors.warning,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Casilla de consentimiento informado.
///
/// Obligatoria. No es adorno legal: la muestra son personas trabajando de noche
/// y la tesis tiene que poder acreditar que cada participante aceptó. Dejarlo
/// fuera de la app significaría acreditarlo con un papel que puede perderse.
///
/// ## Por qué el toque no se delega a `GlassCard.onTap`
///
/// La tarjeta resuelve su `onTap` con un `InkWell` en un `Positioned.fill`
/// **por encima** del contenido. Con esa disposición, cualquier control que
/// viva dentro de la tarjeta queda tapado: la casilla no llegaba a recibir el
/// puntero ni quitando el `IgnorePointer`, porque la capa de encima se comía el
/// toque antes. Quien tocaba exactamente el cuadradito —que es lo que hace
/// cualquiera al ver una casilla— acertaba de rebote, por el manejador de la
/// tarjeta, y en una prueba automatizada eso se delataba como un toque que "no
/// impacta en el widget indicado".
///
/// Aquí el `InkWell` va **debajo** del contenido, envolviéndolo. Así hay dos
/// blancos válidos y ninguno tapa al otro: la casilla responde por sí misma
/// —gana el gesto más interno— y el resto de la tarjeta sigue siendo el blanco
/// grande de 64 dp que pide el sistema de diseño para un dedo con guante.
///
/// `MergeSemantics` mantiene el conjunto como **un solo control** para el lector
/// de pantalla: una casilla con su texto, en lugar de una casilla y un botón
/// que hacen lo mismo.
class _ConsentCard extends StatelessWidget {
  const _ConsentCard({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSizing.radiusSmall);

    return MergeSemantics(
      child: GlassCard(
        // El relleno pasa al `Padding` de dentro del `InkWell`: si se quedara
        // en la tarjeta, la onda del toque se detendría antes del borde y la
        // franja de 16 dp parecería no formar parte del control.
        padding: EdgeInsets.zero,
        borderRadius: AppSizing.radiusSmall,
        borderColor: value
            ? context.colors.success.withValues(alpha: 0.4)
            : context.colors.border,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => onChanged(!value),
            borderRadius: radius,
            splashColor: context.colors.success.withValues(alpha: 0.12),
            child: Padding(
              padding: const EdgeInsets.all(AppSizing.space16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: value,
                    // La casilla es un control de verdad, no un dibujo: tiene su
                    // propio blanco táctil de 48 dp y su propio estado de
                    // accesibilidad.
                    onChanged: (checked) => onChanged(checked ?? false),
                  ),
                  const SizedBox(width: AppSizing.space8),
                  Expanded(
                    child: Text(
                      'El participante conoce el objetivo de la prueba, sabe '
                      'que puede retirarse en cualquier momento y autoriza el '
                      'uso de sus datos de temperatura y de sus respuestas con '
                      'fines académicos. Los resultados se publican con el '
                      'código anónimo, no con el nombre.',
                      style: context.type.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
