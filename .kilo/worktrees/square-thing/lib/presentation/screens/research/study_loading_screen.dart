import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../widgets/foundation/ambient_backdrop.dart';
import '../../widgets/foundation/shimmer_box.dart';
import '../../widgets/research/guard_list_skeleton.dart';

/// Lo que se ve mientras la app lee el estado del estudio en el disco.
///
/// Antes era `Scaffold(body: SizedBox.expand())`: literalmente nada. Duraba un
/// par de frames y por eso pasó desapercibido, pero es **lo primero que ve
/// alguien al abrir la app**, y en un teléfono con el almacenamiento ocupado
/// —o con el estudio ya cargado de sesiones— esos frames se estiran.
///
/// ## Por qué un esqueleto y no un indicador de progreso
///
/// Un `CircularProgressIndicator` dice "espera" y no dice nada más. Un
/// esqueleto dice además **qué va a aparecer**: la silueta que se ve aquí es la
/// de la lista de guardias, que es la pantalla a la que se llega en el caso
/// normal. Cuando el contenido real sustituye al esqueleto, no hay salto de
/// composición porque las dos cosas ocupan el mismo sitio.
///
/// ## Por qué no acierta siempre
///
/// Si había un turno abierto, la app va al control térmico en lugar de a la
/// lista, y entonces el esqueleto habrá anunciado algo distinto de lo que
/// llega. Se asume: el caso de arranque frecuente es sin turno abierto, y la
/// alternativa —un esqueleto neutro que no se parezca a nada— renuncia a lo
/// único que hace útil a un esqueleto.
class StudyLoadingScreen extends StatelessWidget {
  const StudyLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AmbientBackdrop(
        accent: context.colors.brand,
        showHalo: false,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizing.screenPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSizing.space24),
                // Silueta del título de la barra superior.
                const ShimmerBox(width: 160, height: 26),
                const SizedBox(height: AppSizing.space32),

                const GuardListSkeleton(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
