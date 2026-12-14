import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import 'package:a_core/core/spell_check/app_spell_check.dart';
import '../../domain/entities/routine.dart';
import 'exercise_card.dart';

class BlockEditor extends StatefulWidget {
  final Block block;

  /// Si el bloque está expandido (lo controla la página, para poder
  /// colapsar/expandir todo y colapsar bloques completados).
  final bool expanded;
  final VoidCallback onToggleExpanded;

  /// Cambios estructurales (agregar/quitar/marcar): la página reconstruye.
  final ValueChanged<Block> onChanged;

  /// Cambios de texto (etiqueta, nombres, reps/peso): la página solo
  /// guarda el modelo, sin reconstruir el árbol.
  final ValueChanged<Block> onSilentChanged;

  final VoidCallback onDelete;

  /// Índice del item dentro del ReorderableListView de la página,
  /// para el handle de arrastre del bloque.
  final int dragIndex;

  const BlockEditor({
    super.key,
    required this.block,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onChanged,
    required this.onSilentChanged,
    required this.onDelete,
    required this.dragIndex,
  });

  @override
  State<BlockEditor> createState() => _BlockEditorState();
}

class _BlockEditorState extends State<BlockEditor> {
  static const _uuid = Uuid();
  late final TextEditingController _labelCtrl;

  /// Copia local del bloque: los cambios silenciosos (tecleo) la mutan
  /// sin pasar por un rebuild de la página, así las acciones estructurales
  /// siguientes parten siempre del estado más reciente.
  late Block _block;

  @override
  void initState() {
    super.initState();
    _block = widget.block;
    _labelCtrl = TextEditingController(text: _block.label ?? '');
  }

  @override
  void didUpdateWidget(covariant BlockEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _block = widget.block;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  void _emit(Block b, {bool rebuild = true}) {
    _block = b;
    rebuild ? widget.onChanged(b) : widget.onSilentChanged(b);
  }

  void _changeSeries(int delta) {
    final n = _block.series + delta;
    if (n < 1) return;
    _emit(_block.withSeries(n));
  }

  void _addExercise() {
    final exercise = Exercise(
      id: _uuid.v4(),
      name: '',
      sets: List.generate(_block.series, (_) => const SetEntry()),
    );
    _emit(_block.copyWith(exercises: [..._block.exercises, exercise]));
  }

  void _updateExercise(Exercise updated, {bool rebuild = true}) {
    final list = _block.exercises
        .map((e) => e.id == updated.id ? updated : e)
        .toList();
    _emit(_block.copyWith(exercises: list), rebuild: rebuild);
  }

  void _deleteExercise(Exercise e) {
    final index = _block.exercises.indexWhere((x) => x.id == e.id);
    if (index < 0) return;
    final list = [..._block.exercises]..removeAt(index);
    _emit(_block.copyWith(exercises: list));

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            e.name.isEmpty ? 'Ejercicio eliminado' : '"${e.name}" eliminado',
          ),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () {
              final restored = [..._block.exercises];
              restored.insert(index.clamp(0, restored.length), e);
              _emit(_block.copyWith(exercises: restored));
            },
          ),
        ),
      );
  }

  void _reorderExercise(int oldIndex, int newIndex) {
    final list = [..._block.exercises];
    list.insert(newIndex, list.removeAt(oldIndex));
    _emit(_block.copyWith(exercises: list));
  }

  int get _doneCount => _block.exercises.where((e) => e.done).length;

  String _collapsedSummary(Block block) {
    final label = (block.label == null || block.label!.trim().isEmpty)
        ? 'Bloque'
        : block.label!;
    final n = block.exercises.length;
    return '$label · ${block.series} series · $n ${n == 1 ? 'ejercicio' : 'ejercicios'}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final expanded = widget.expanded;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Encabezado: handle + chevron + etiqueta + resumen + eliminar ──
            Row(
              children: [
                ReorderableDelayedDragStartListener(
                  index: widget.dragIndex,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Icon(
                      Icons.drag_indicator,
                      size: 20,
                      color: theme.colorScheme.onSurface.withOpacity(0.35),
                    ),
                  ),
                ),
                InkWell(
                  onTap: widget.onToggleExpanded,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      expanded ? Icons.expand_more : Icons.chevron_right,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: expanded
                      ? TextField(
                          controller: _labelCtrl,
                          spellCheckConfiguration: AppSpellCheck.configuration,
                          contextMenuBuilder: AppSpellCheck.contextMenuBuilder,
                          decoration: const InputDecoration(
                            hintText: 'Etiqueta (ej. Bloque A)',
                            isDense: true,
                            border: InputBorder.none,
                          ),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          onChanged: (v) =>
                              _emit(_block.copyWith(label: v), rebuild: false),
                        )
                      : InkWell(
                          onTap: widget.onToggleExpanded,
                          child: Text(
                            _collapsedSummary(_block),
                            style: theme.textTheme.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                ),
                if (!expanded && _block.exercises.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      '$_doneCount/${_block.exercises.length}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: _doneCount == _block.exercises.length
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurface.withOpacity(0.5),
                      ),
                    ),
                  ),
                IconButton(
                  icon: Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: theme.colorScheme.error,
                  ),
                  tooltip: 'Eliminar bloque',
                  onPressed: widget.onDelete,
                ),
              ],
            ),

            if (expanded)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Stepper de series ──
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withOpacity(0.28),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Series del bloque',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurface.withOpacity(
                                0.6,
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              size: 20,
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: _block.series > 1
                                ? () => _changeSeries(-1)
                                : null,
                          ),
                          Text(
                            '${_block.series}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 20,
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _changeSeries(1),
                          ),
                        ],
                      ),
                    ),

                    // ── Ejercicios (reordenables) ──
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: _block.exercises.length,
                      onReorderItem: _reorderExercise,
                      itemBuilder: (context, i) {
                        final e = _block.exercises[i];
                        return Dismissible(
                          key: ValueKey(e.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 16),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.delete_outline,
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                          onDismissed: (_) => _deleteExercise(e),
                          child: ExerciseCard(
                            exercise: e,
                            onChanged: _updateExercise,
                            onSilentChanged: (u) =>
                                _updateExercise(u, rebuild: false),
                            dragHandle: ReorderableDelayedDragStartListener(
                              index: i,
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(
                                  Icons.drag_indicator,
                                  size: 18,
                                  color: theme.colorScheme.onSurface
                                      .withOpacity(0.3),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _addExercise,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Agregar ejercicio'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
