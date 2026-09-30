import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/research/guard_profile.dart';
import '../../../domain/entities/research/study_statistics.dart';
import '../../providers/research_provider.dart';
import '../../widgets/foundation/empty_state.dart';
import '../../widgets/foundation/entrance.dart';
import '../../widgets/foundation/glass_card.dart';
import '../../widgets/foundation/gradient_button.dart';
import '../../widgets/research/guard_avatar.dart';
import 'participant_form_screen.dart';
import 'study_admin_screen.dart';
import '../../widgets/foundation/ambient_backdrop.dart';

/// Puerta del protocolo: quién va a usar la prenda esta noche.
///
/// Sustituye al formulario como primera pantalla del turno. Con ocho guardias se
/// podía teclear el nombre cada noche; con treinta, escribirlo a mano es la vía
/// directa a dos fichas del mismo participante —"J. Pérez" y "Juan Pérez"— y a
/// una muestra que ya no se puede agrupar.
///
/// ## Elegir antes que escribir
///
/// El camino principal es tocar un nombre de la lista. Registrar a alguien nuevo
/// existe, pero está abajo y es el camino largo: se recorre ocho veces en todo
/// el estudio, mientras que elegir de la lista se recorre cada noche.
///
/// ## Por qué un botón de bloque y no un FAB
///
/// Un `FloatingActionButton` mide 56 dp y el sistema de diseño exige 64
/// ([AppSizing.touchMin]) porque el guante engorda la yema del dedo. Además
/// flotaría justo encima del último guardia de la lista, que es donde va a caer
/// el pulgar. La barra inferior fija cumple el mínimo táctil y no tapa nada.
class GuardPickerScreen extends StatefulWidget {
  const GuardPickerScreen({super.key});

  /// A partir de cuántos guardias aparece el buscador.
  ///
  /// Con ocho la lista entra casi entera en pantalla y un campo de búsqueda
  /// sólo robaría el espacio donde deberían verse los nombres. A partir de ahí
  /// hay que desplazarse para encontrar a alguien, y entonces sí compensa.
  static const int searchThreshold = 8;

  @override
  State<GuardPickerScreen> createState() => _GuardPickerScreenState();
}

class _GuardPickerScreenState extends State<GuardPickerScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openForm({GuardProfile? guard}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ParticipantFormScreen(guard: guard)),
    );
  }

  /// Filtra por nombre o por código, sin distinguir mayúsculas ni acentos.
  ///
  /// Buscar "perez" tiene que encontrar a "Pérez": a las tres de la mañana
  /// nadie va a buscar el acento en el teclado, y un buscador que no devuelve
  /// nada se interpreta como que el guardia no está registrado.
  List<GuardProfile> _filter(List<GuardProfile> guards) {
    final query = _normalize(_query);
    if (query.isEmpty) return guards;
    return guards
        .where(
          (guard) =>
              _normalize(guard.fullName).contains(query) ||
              _normalize(guard.code).contains(query),
        )
        .toList();
  }

  static String _normalize(String value) {
    const accented = 'áàäâãéèëêíìïîóòöôõúùüûñç';
    const plain = 'aaaaaeeeeiiiiooooouuuunc';

    final buffer = StringBuffer();
    for (final rune in value.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      final index = accented.indexOf(char);
      buffer.write(index < 0 ? char : plain[index]);
    }
    return buffer.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final research = context.watch<ResearchProvider>();
    final guards = research.activeGuards;
    final visible = _filter(guards);
    final stats = research.statistics;
    final showSearch = guards.length >= GuardPickerScreen.searchThreshold;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSizing.screenPadding,
        title: const Text('Elegir guardia'),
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
        accent: context.colors.brand,
        showHalo: false,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              if (showSearch)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSizing.screenPadding,
                    AppSizing.space8,
                    AppSizing.screenPadding,
                    AppSizing.space16,
                  ),
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    style: context.type.bodyLarge,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Buscar por nombre o código',
                      prefixIcon: const Icon(Icons.search_rounded),
                      // El botón de limpiar sólo aparece cuando hay algo que
                      // limpiar: un aspa permanente en un campo vacío invita a
                      // pulsarla y no hace nada.
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              tooltip: 'Limpiar búsqueda',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                  ),
                ),

              Expanded(
                child: guards.isEmpty
                    ? EmptyState(
                        icon: Icons.groups_outlined,
                        title: 'Todavía no hay guardias',
                        message:
                            'Registra al primer participante para empezar a '
                            'recolectar turnos.',
                        action: GradientButton(
                          label: 'REGISTRAR GUARDIA',
                          icon: Icons.person_add_alt_1_rounded,
                          expand: false,
                          onPressed: _openForm,
                        ),
                      )
                    : visible.isEmpty
                    ? EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'Sin coincidencias',
                        message:
                            'Ningún guardia activo coincide con "$_query". '
                            'Revisa el texto o registra uno nuevo.',
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          AppSizing.screenPadding,
                          showSearch ? 0 : AppSizing.space8,
                          AppSizing.screenPadding,
                          AppSizing.space24,
                        ),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSizing.space12),
                        itemBuilder: (context, index) {
                          final guard = visible[index];
                          // La misma cascada que el resto de la app. El tope de
                          // `Entrance` evita que con treinta guardias el último
                          // entre segundo y medio después del primero.
                          return Entrance(
                            index: index,
                            child: _GuardTile(
                              guard: guard,
                              stats: _statsOf(stats, guard),
                              onTap: () => _openForm(guard: guard),
                            ),
                          );
                        },
                      ),
              ),

              // Barra inferior fija. Se queda a la vista con la lista
              // desplazada: el guardia nuevo puede aparecer en cualquier
              // momento del trabajo de campo, y buscar el botón al final de
              // treinta nombres sería absurdo.
              if (guards.isNotEmpty)
                Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSizing.screenPadding,
                    AppSizing.space12,
                    AppSizing.screenPadding,
                    AppSizing.space20,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: context.colors.border),
                    ),
                  ),
                  child: GradientButton(
                    label: 'AÑADIR NUEVO GUARDIA',
                    icon: Icons.person_add_alt_1_rounded,
                    variant: GradientButtonVariant.outlined,
                    onPressed: _openForm,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static GuardStatistics? _statsOf(StudyStatistics stats, GuardProfile guard) {
    for (final entry in stats.guards) {
      if (entry.guard.id == guard.id) return entry;
    }
    return null;
  }
}

/// Una fila de la lista.
///
/// `ListTile` dentro de la tarjeta de vidrio en lugar de suelto sobre el fondo:
/// así cada guardia es un blanco táctil delimitado —72 dp de alto, por encima
/// del mínimo con guantes— y no una línea de texto entre otras.
class _GuardTile extends StatelessWidget {
  const _GuardTile({
    required this.guard,
    required this.stats,
    required this.onTap,
  });

  final GuardProfile guard;
  final GuardStatistics? stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final completed = stats?.completedCount ?? 0;

    return GlassCard(
      padding: EdgeInsets.zero,
      borderRadius: AppSizing.radiusSmall,
      onTap: onTap,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSizing.space16,
          vertical: AppSizing.space8,
        ),
        minVerticalPadding: AppSizing.space12,
        // Sin `onTap` propio: el toque lo gestiona la tarjeta entera, que es el
        // blanco grande. Tampoco `enabled: false`, que además teñiría los
        // rótulos con los colores de control deshabilitado.
        leading: GuardAvatar(guard: guard),
        title: Text(
          guard.fullName,
          style: context.type.cardTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            '${guard.code} · turno ${guard.shift.label.toLowerCase()}',
            style: context.type.bodySmall.copyWith(
              color: context.colors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Turnos ya completados. Le dice a la investigadora a quién le
            // falta la noche sin tener que abrir el panel.
            if (completed > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizing.radiusPill),
                  color: context.colors.success.withValues(alpha: 0.16),
                  border: Border.all(
                    color: context.colors.success.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  completed == 1 ? '1 turno' : '$completed turnos',
                  style: context.type.pill.copyWith(
                    color: context.colors.success,
                  ),
                ),
              )
            else
              Text(
                'Pendiente',
                style: context.type.bodySmall.copyWith(
                  color: context.colors.textMuted,
                ),
              ),
            const SizedBox(width: AppSizing.space4),
            Icon(
              Icons.chevron_right_rounded,
              color: context.colors.textMuted,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
