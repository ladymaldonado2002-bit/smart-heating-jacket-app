import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../../domain/entities/research/survey.dart';
import '../../providers/research_provider.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/gradient_button.dart';
import '../../widgets/research/likert_selector.dart';
import '../../widgets/foundation/ambient_backdrop.dart';

/// Encuesta de satisfacción al cierre del turno.
///
/// ## Una pregunta por pantalla
///
/// La alternativa —las cuatro en una lista con scroll— cabe en menos código,
/// pero obliga a leer y a desplazarse a la vez, y la respuesta que queda a medio
/// camino de la pantalla se toca mal. Aquí cada ítem ocupa el alto completo: el
/// enunciado arriba, cinco blancos táctiles grandes abajo, y nada más que decidir.
///
/// ## Avance automático
///
/// Al elegir una opción la app pasa sola a la siguiente pregunta tras una pausa
/// corta. La pausa no es estética: es el tiempo que el participante necesita
/// para *ver* que su toque quedó registrado. Sin ella parecería que la app se
/// adelantó a la respuesta.
///
/// ## Sin salida lateral
///
/// El botón físico de atrás está bloqueado. En este punto la sesión tiene once
/// horas de datos térmicos y ninguna encuesta; dejar salir al participante sería
/// perder la noche entera. La única salida es contestar, o que la investigadora
/// descarte la sesión a propósito desde el menú.
class SurveyScreen extends StatefulWidget {
  const SurveyScreen({super.key});

  @override
  State<SurveyScreen> createState() => _SurveyScreenState();
}

class _SurveyScreenState extends State<SurveyScreen> {
  final _pageController = PageController();
  final _commentController = TextEditingController();
  final Map<String, int> _answers = {};

  int _page = 0;

  /// Páginas: una por ítem más la de cierre.
  int get _pageCount => SurveyCatalog.questions.length + 1;

  bool get _isComplete =>
      SurveyCatalog.questions.every((q) => _answers.containsKey(q.id));

  @override
  void dispose() {
    _pageController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  void _answer(SurveyQuestion question, int value) {
    setState(() => _answers[question.id] = value);

    final index = SurveyCatalog.questions.indexOf(question);
    if (index >= SurveyCatalog.questions.length - 1 && !_isComplete) return;

    Future.delayed(AppMotion.confirm, () {
      if (!mounted || _page != index) return;
      _pageController.nextPage(
        duration: AppMotion.slow,
        curve: AppMotion.standard,
      );
    });
  }

  void _goTo(int page) {
    _pageController.animateToPage(
      page,
      duration: AppMotion.confirm,
      curve: AppMotion.standard,
    );
  }

  Future<void> _submit() async {
    if (!_isComplete) return;

    HapticFeedback.mediumImpact();
    final comment = _commentController.text.trim();

    await context.read<ResearchProvider>().submitSurvey(
      SurveyResponse(
        answers: Map<String, int>.of(_answers),
        submittedAt: DateTime.now(),
        comment: comment.isEmpty ? null : comment,
      ),
    );
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Descartar esta sesión?'),
        content: const Text(
          'Se borrarán los datos de temperatura de la noche y no se guardará '
          'ninguna encuesta. Úsalo sólo si el turno no se pudo completar por un '
          'motivo ajeno al prototipo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Volver a la encuesta'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: context.colors.danger,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );

    if (discard != true || !mounted) return;
    await context.read<ResearchProvider>().discardOpenShift();
  }

  @override
  Widget build(BuildContext context) {
    final research = context.watch<ResearchProvider>();
    final participant = research.session?.participant;
    final accent = context.colors.brand;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Contesta las cuatro preguntas para cerrar el turno.',
              ),
            ),
          );
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: AppSizing.screenPadding,
          automaticallyImplyLeading: false,
          title: const Text('Evaluación del turno'),
          actions: [
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Descartar sesión',
              onPressed: _confirmDiscard,
            ),
            const SizedBox(width: AppSizing.space8),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(44),
            child: _SurveyProgress(
              page: _page,
              pageCount: _pageCount,
              participantLabel: participant?.shortLabel ?? '',
            ),
          ),
        ),
        body: AmbientBackdrop(
          accent: accent,
          showHalo: false,
          child: SafeArea(
            top: false,
            child: PageView(
              controller: _pageController,
              // Sin gesto de arrastre: se avanza contestando. Un deslizamiento
              // accidental con la manga del abrigo no debe saltarse un ítem.
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (page) => setState(() => _page = page),
              children: [
                for (final question in SurveyCatalog.questions)
                  _QuestionPage(
                    question: question,
                    index: SurveyCatalog.questions.indexOf(question),
                    value: _answers[question.id],
                    onChanged: (value) => _answer(question, value),
                    onBack: SurveyCatalog.questions.indexOf(question) == 0
                        ? null
                        : () => _goTo(
                            SurveyCatalog.questions.indexOf(question) - 1,
                          ),
                  ),
                _ClosingPage(
                  answers: _answers,
                  commentController: _commentController,
                  isBusy: research.isBusy,
                  onEdit: _goTo,
                  onSubmit: _isComplete ? _submit : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra de avance con el código del participante.
///
/// El código visible es una comprobación barata contra el error más caro del
/// trabajo de campo: contestar la encuesta de G4 creyendo que es la de G5.
class _SurveyProgress extends StatelessWidget {
  const _SurveyProgress({
    required this.page,
    required this.pageCount,
    required this.participantLabel,
  });

  final int page;
  final int pageCount;
  final String participantLabel;

  @override
  Widget build(BuildContext context) {
    final isClosing = page >= pageCount - 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizing.screenPadding,
        0,
        AppSizing.screenPadding,
        AppSizing.space12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isClosing
                      ? 'REVISIÓN Y ENVÍO'
                      : 'PREGUNTA ${page + 1} DE ${pageCount - 1}',
                  style: context.type.overline,
                ),
              ),
              Text(
                participantLabel,
                style: context.type.overline.copyWith(
                  color: context.colors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizing.space8),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizing.radiusPill),
            child: LinearProgressIndicator(
              value: (page + 1) / pageCount,
              minHeight: 6,
              backgroundColor: context.colors.gaugeTrack,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionPage extends StatelessWidget {
  const _QuestionPage({
    required this.question,
    required this.index,
    required this.value,
    required this.onChanged,
    required this.onBack,
  });

  final SurveyQuestion question;
  final int index;
  final int? value;
  final ValueChanged<int> onChanged;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSizing.screenPadding,
        AppSizing.space8,
        AppSizing.screenPadding,
        AppSizing.space32,
      ),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                question.dimension.toUpperCase(),
                style: context.type.overline.copyWith(
                  color: context.colors.brand,
                ),
              ),
              const SizedBox(height: AppSizing.space12),
              Text(question.prompt, style: context.type.sectionTitle),
              const SizedBox(height: AppSizing.space8),
              Text(
                question.helper,
                style: context.type.bodySmall.copyWith(
                  color: context.colors.textMuted,
                ),
              ),
              const SizedBox(height: AppSizing.space12),
              // La característica ISO no es para el guardia, pero ponerla a la
              // vista evita que el instrumento y el marco teórico se separen: si
              // alguien reescribe la pregunta, ve aquí mismo qué dice medir.
              Row(
                children: [
                  Icon(
                    Icons.verified_outlined,
                    size: 14,
                    color: context.colors.textMuted,
                  ),
                  const SizedBox(width: AppSizing.space4),
                  Expanded(
                    child: Text(
                      'ISO/IEC 25010 · ${question.isoCharacteristic}',
                      style: context.type.caption,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSizing.space20),
        LikertSelector(
          question: question,
          value: value,
          onChanged: onChanged,
        ),
        if (onBack != null) ...[
          const SizedBox(height: AppSizing.space8),
          Center(
            child: TextButton.icon(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded, size: 20),
              label: const Text('Pregunta anterior'),
            ),
          ),
        ],
      ],
    );
  }
}

/// Página de cierre: repaso de lo contestado, observación libre y envío.
class _ClosingPage extends StatelessWidget {
  const _ClosingPage({
    required this.answers,
    required this.commentController,
    required this.isBusy,
    required this.onEdit,
    required this.onSubmit,
  });

  final Map<String, int> answers;
  final TextEditingController commentController;
  final bool isBusy;
  final ValueChanged<int> onEdit;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSizing.screenPadding,
        AppSizing.space8,
        AppSizing.screenPadding,
        AppSizing.space32,
      ),
      children: [
        Text('Revisa tus respuestas', style: context.type.screenTitle),
        const SizedBox(height: AppSizing.space8),
        Text(
          'Toca cualquiera para cambiarla antes de enviar.',
          style: context.type.body.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSizing.space20),

        for (final question in SurveyCatalog.questions)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizing.space12),
            child: _AnswerRow(
              question: question,
              value: answers[question.id],
              onTap: () => onEdit(SurveyCatalog.questions.indexOf(question)),
            ),
          ),

        const SizedBox(height: AppSizing.space12),

        TextField(
          controller: commentController,
          maxLines: 4,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          style: context.type.body,
          decoration: const InputDecoration(
            labelText: '¿Algo más que quieras contar? (opcional)',
            hintText:
                'Por ejemplo: en qué momento de la noche sentiste más frío.',
            alignLabelWithHint: true,
          ),
        ),

        const SizedBox(height: AppSizing.space16),

        GradientButton(
          label: 'ENVIAR Y CERRAR TURNO',
          icon: Icons.send_rounded,
          isLoading: isBusy,
          onPressed: isBusy ? null : onSubmit,
        ),

        if (onSubmit == null) ...[
          const SizedBox(height: AppSizing.space12),
          Text(
            'Faltan preguntas por contestar.',
            textAlign: TextAlign.center,
            style: context.type.bodySmall.copyWith(
              color: context.colors.warning,
            ),
          ),
        ],
      ],
    );
  }
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({
    required this.question,
    required this.value,
    required this.onTap,
  });

  final SurveyQuestion question;
  final int? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final answered = value != null;

    return GlassCard(
      padding: const EdgeInsets.all(AppSizing.space16),
      borderRadius: AppSizing.radiusSmall,
      borderColor: answered
          ? context.colors.border
          : context.colors.warning.withValues(alpha: 0.5),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(question.dimension, style: context.type.overline),
                const SizedBox(height: 4),
                Text(
                  answered ? question.anchorFor(value!) : 'Sin contestar',
                  style: context.type.cardTitle.copyWith(
                    color: answered
                        ? context.colors.textPrimary
                        : context.colors.warning,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSizing.space12),
          if (answered)
            Text(
              '$value/${SurveyCatalog.scalePoints}',
              style: context.type.pill.copyWith(
                color: context.colors.textMuted,
              ),
            )
          else
            Icon(
              Icons.error_outline_rounded,
              color: context.colors.warning,
              size: 22,
            ),
          const SizedBox(width: AppSizing.space8),
          Icon(
            Icons.chevron_right_rounded,
            color: context.colors.textMuted,
            size: 22,
          ),
        ],
      ),
    );
  }
}
