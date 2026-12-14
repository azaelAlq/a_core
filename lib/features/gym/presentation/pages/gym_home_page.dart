import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:a_core/core/routes/app_router.dart';
import 'package:a_core/core/spell_check/app_spell_check.dart';
import 'package:a_core/features/auth/presentation/provider/auth_provider.dart';

import '../../domain/entities/routine.dart';
import '../provider/gym_provider.dart';
import 'routine_editor_page.dart';

class GymHomePage extends StatefulWidget {
  const GymHomePage({super.key});

  @override
  State<GymHomePage> createState() => _GymHomePageState();
}

class _GymHomePageState extends State<GymHomePage> {
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = context.read<AuthProvider>().user?.uid;
      if (uid != null) context.read<GymProvider>().init(uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    final gym = context.watch<GymProvider>();
    final uid = context.read<AuthProvider>().user?.uid ?? '';

    final width = MediaQuery.of(context).size.width;
    final columns = width >= 1200 ? 3 : (width >= 700 ? 2 : 1);
    final isMobile = width < 700;
    final routines = _showArchived ? gym.archivedRoutines : gym.activeRoutines;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_showArchived ? 'Rutinas archivadas' : 'Gym'),
            Text(
              _showArchived
                  ? 'Restaura una rutina para volver a usarla'
                  : 'Tu espacio de entrenamiento',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.home),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.directions_run),
            tooltip: 'Carrera',
            onPressed: () => context.push(AppRoutes.gymCarrera),
          ),
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Historial de sesiones',
            onPressed: () => context.push(AppRoutes.gymHistory),
          ),
          IconButton(
            icon: Badge(
              isLabelVisible: gym.archivedRoutines.isNotEmpty,
              label: Text('${gym.archivedRoutines.length}'),
              child: Icon(
                _showArchived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
              ),
            ),
            tooltip: _showArchived ? 'Ver rutinas activas' : 'Ver archivadas',
            onPressed: () => setState(() => _showArchived = !_showArchived),
          ),
          if (!_showArchived)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Nueva rutina',
              onPressed: () => _createRoutine(uid),
            ),
        ],
      ),
      body: routines.isEmpty
          ? _showArchived
                ? const _ArchivedEmptyState()
                : _EmptyState(onAdd: () => _createRoutine(uid))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: columns == 1
                    ? ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                        itemCount: routines.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 16),
                        itemBuilder: (context, i) => _card(routines[i], uid),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          mainAxisExtent: 136,
                        ),
                        itemCount: routines.length,
                        itemBuilder: (context, i) => _card(routines[i], uid),
                      ),
              ),
            ),
      floatingActionButton: !_showArchived && isMobile && routines.isNotEmpty
          ? FloatingActionButton(
              onPressed: () => _createRoutine(uid),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _card(Routine routine, String uid) {
    return _RoutineCard(
      routine: routine,
      sessionActive:
          context.read<GymProvider>().activeSessionFor(routine.id) != null,
      onOpen: () => _openEditor(routine),
      onArchive: () => _setArchived(uid, routine, !routine.isArchived),
      onDelete: () => _deleteRoutine(uid, routine),
    );
  }

  Future<void> _createRoutine(String uid) async {
    final nameCtrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva rutina'),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          spellCheckConfiguration: AppSpellCheck.configuration,
          contextMenuBuilder: AppSpellCheck.contextMenuBuilder,
          decoration: const InputDecoration(
            labelText: 'Nombre',
            hintText: 'Ej. Pierna · Lunes',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(nameCtrl.text),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;

    final routine = await context.read<GymProvider>().createRoutine(
      uid,
      name: name.trim(),
    );
    if (routine != null && mounted) _openEditor(routine);
  }

  void _openEditor(Routine routine) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<GymProvider>(),
          child: RoutineEditorPage(routine: routine),
        ),
      ),
    );
  }

  Future<void> _setArchived(String uid, Routine routine, bool archived) async {
    await context.read<GymProvider>().setRoutineArchived(
      uid,
      routine,
      archived,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(archived ? 'Rutina archivada' : 'Rutina restaurada'),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => context.read<GymProvider>().setRoutineArchived(
              uid,
              routine,
              !archived,
            ),
          ),
        ),
      );
  }

  Future<void> _deleteRoutine(String uid, Routine routine) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar rutina'),
        content: Text('¿Seguro que quieres eliminar "${routine.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await context.read<GymProvider>().deleteRoutine(uid, routine.id);
    }
  }
}

// ─────────────────────────────────────────────
class _RoutineCard extends StatelessWidget {
  final Routine routine;
  final bool sessionActive;
  final VoidCallback onOpen;
  final VoidCallback onArchive;
  final VoidCallback onDelete;

  const _RoutineCard({
    required this.routine,
    required this.sessionActive,
    required this.onOpen,
    required this.onArchive,
    required this.onDelete,
  });

  /// Paleta de acentos derivada del id, para distinguir rutinas de un
  /// vistazo sin que el usuario tenga que configurar nada.
  static const _accents = [
    Color(0xFF7C4DFF),
    Color(0xFF00BFA5),
    Color(0xFFFF8A65),
    Color(0xFF40C4FF),
    Color(0xFFFFD740),
    Color(0xFFF06292),
    Color(0xFF69F0AE),
    Color(0xFFFFAB40),
  ];

  Color get _accent => _accents[routine.id.hashCode.abs() % _accents.length];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = routine.blocks.length;
    final e = routine.totalExercises;
    final summary =
        '$b ${b == 1 ? 'bloque' : 'bloques'} · $e ${e == 1 ? 'ejercicio' : 'ejercicios'}';

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: IntrinsicHeight(
          child: Row(
            children: [
              // Franja de acento por rutina
              Container(width: 4, color: _accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _accent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          routine.emoji,
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              routine.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  summary,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurface
                                        .withOpacity(0.62),
                                  ),
                                ),
                                if (sessionActive) const _ActiveBadge(),
                              ],
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Opciones de rutina',
                        icon: const Icon(Icons.more_vert),
                        onSelected: (action) {
                          if (action == 'archive') onArchive();
                          if (action == 'delete') onDelete();
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'archive',
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                routine.isArchived
                                    ? Icons.unarchive_outlined
                                    : Icons.archive_outlined,
                              ),
                              title: Text(
                                routine.isArchived ? 'Restaurar' : 'Archivar',
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.delete_outline,
                                color: theme.colorScheme.error,
                              ),
                              title: Text(
                                'Eliminar',
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'En curso',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onPrimaryContainer,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
class _ArchivedEmptyState extends StatelessWidget {
  const _ArchivedEmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.archive_outlined,
              size: 48,
              color: theme.colorScheme.onSurface.withOpacity(0.35),
            ),
            const SizedBox(height: 16),
            Text(
              'No tienes rutinas archivadas',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Archiva las que no uses por ahora; podrás restaurarlas aquí.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.fitness_center_outlined,
            size: 56,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'Aún no tienes rutinas',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              'Crea tu primera rutina y edítala como una libreta de entrenamiento.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Crear primera rutina'),
          ),
        ],
      ),
    );
  }
}
