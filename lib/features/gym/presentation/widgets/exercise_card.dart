import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:a_core/core/spell_check/app_spell_check.dart';
import '../../domain/entities/routine.dart';

class ExerciseCard extends StatefulWidget {
  final Exercise exercise;

  /// Cambios estructurales (done, perSide): el árbol se reconstruye.
  final ValueChanged<Exercise> onChanged;

  /// Cambios de texto (nombre, reps, peso, notas): solo se guarda el
  /// modelo, sin reconstruir — el controller ya muestra el texto.
  final ValueChanged<Exercise> onSilentChanged;

  /// Handle para reordenar el ejercicio dentro del bloque.
  final Widget dragHandle;

  const ExerciseCard({
    super.key,
    required this.exercise,
    required this.onChanged,
    required this.onSilentChanged,
    required this.dragHandle,
  });

  @override
  State<ExerciseCard> createState() => _ExerciseCardState();
}

class _ExerciseCardState extends State<ExerciseCard> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _notesCtrl;
  final List<TextEditingController> _repsCtrls = [];
  final List<TextEditingController> _weightCtrls = [];

  /// Copia local del ejercicio: los cambios silenciosos (tecleo) la mutan
  /// para que acciones posteriores partan del estado más reciente aunque
  /// no haya habido rebuild.
  late Exercise _exercise;

  @override
  void initState() {
    super.initState();
    _exercise = widget.exercise;
    _nameCtrl = TextEditingController(text: _exercise.name);
    _notesCtrl = TextEditingController(text: _exercise.notes ?? '');
    _syncSetControllers();
  }

  @override
  void didUpdateWidget(covariant ExerciseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _exercise = widget.exercise;
    // Solo ajusta filas cuando cambia el número de series del bloque;
    // el texto de cada celda lo gobierna su propio controller.
    if (_exercise.sets.length != _repsCtrls.length) _syncSetControllers();
  }

  /// Ajusta el número de controllers al número de series. No hace falta
  /// setState: siempre se llama desde initState o didUpdateWidget, y en
  /// ambos casos el framework reconstruye a continuación.
  void _syncSetControllers() {
    final sets = _exercise.sets;
    while (_repsCtrls.length > sets.length) {
      _repsCtrls.removeLast().dispose();
      _weightCtrls.removeLast().dispose();
    }
    while (_repsCtrls.length < sets.length) {
      final i = _repsCtrls.length;
      _repsCtrls.add(
        TextEditingController(text: sets[i].reps?.toString() ?? ''),
      );
      _weightCtrls.add(
        TextEditingController(text: _formatWeight(sets[i].weight)),
      );
    }
  }

  static String _formatWeight(double? w) {
    if (w == null) return '';
    return w == w.roundToDouble() ? w.toInt().toString() : w.toString();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    for (final c in _repsCtrls) {
      c.dispose();
    }
    for (final c in _weightCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _emit(Exercise e, {bool rebuild = false}) {
    _exercise = e;
    rebuild ? widget.onChanged(e) : widget.onSilentChanged(e);
  }

  void _onSetChanged(int i, {String? reps, String? weight}) {
    final sets = [..._exercise.sets];
    final old = sets[i];
    sets[i] = SetEntry(
      reps: reps != null ? int.tryParse(reps) : old.reps,
      weight: weight != null
          ? double.tryParse(weight.replaceAll(',', '.'))
          : old.weight,
    );
    _emit(_exercise.copyWith(sets: sets));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = _exercise;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(4, 2, 8, 8),
      decoration: BoxDecoration(
        color: e.done
            ? theme.colorScheme.primary.withOpacity(0.06)
            : theme.colorScheme.surfaceContainerHighest.withOpacity(0.28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: e.done
              ? theme.colorScheme.primary.withOpacity(0.22)
              : theme.colorScheme.outline.withOpacity(0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Encabezado: handle + done + nombre ──
          Row(
            children: [
              widget.dragHandle,
              SizedBox(
                width: 40,
                height: 40,
                child: Checkbox(
                  value: e.done,
                  visualDensity: VisualDensity.compact,
                  onChanged: (v) =>
                      _emit(e.copyWith(done: v ?? false), rebuild: true),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
                  spellCheckConfiguration: AppSpellCheck.configuration,
                  contextMenuBuilder: AppSpellCheck.contextMenuBuilder,
                  decoration: const InputDecoration(
                    hintText: 'Nombre del ejercicio',
                    isDense: true,
                    border: InputBorder.none,
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    decoration: e.done ? TextDecoration.lineThrough : null,
                    color: e.done
                        ? theme.colorScheme.onSurface.withOpacity(0.5)
                        : null,
                  ),
                  onChanged: (v) => _emit(e.copyWith(name: v)),
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Peso completo / por lado ──
                Center(
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Peso completo')),
                      ButtonSegment(value: true, label: Text('Por lado')),
                    ],
                    selected: {e.perSide},
                    showSelectedIcon: false,
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const WidgetStatePropertyAll(Size(0, 32)),
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 10),
                      ),
                      textStyle: WidgetStatePropertyAll(
                        theme.textTheme.labelSmall,
                      ),
                      shape: WidgetStatePropertyAll(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    onSelectionChanged: (s) =>
                        _emit(e.copyWith(perSide: s.first), rebuild: true),
                  ),
                ),
                const SizedBox(height: 10),

                // ── Tabla de series ──
                Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text('Serie', style: _headerStyle(theme)),
                    ),
                    Expanded(child: Text('Reps', style: _headerStyle(theme))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        e.perSide ? 'Peso/lado' : 'Peso',
                        style: _headerStyle(theme),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...List.generate(e.sets.length, (i) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 44,
                          child: Text(
                            '${i + 1}',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _repsCtrls[i],
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              hintText: '—',
                              isDense: true,
                            ),
                            onChanged: (v) => _onSetChanged(i, reps: v),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _weightCtrls[i],
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            decoration: const InputDecoration(
                              hintText: '—',
                              isDense: true,
                            ),
                            onChanged: (v) => _onSetChanged(i, weight: v),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                // ── Notas ──
                const SizedBox(height: 4),
                TextField(
                  controller: _notesCtrl,
                  spellCheckConfiguration: AppSpellCheck.configuration,
                  contextMenuBuilder: AppSpellCheck.contextMenuBuilder,
                  decoration: const InputDecoration(
                    hintText: 'Notas (opcional)',
                    isDense: true,
                    border: InputBorder.none,
                  ),
                  style: theme.textTheme.bodySmall,
                  onChanged: (v) => _emit(e.copyWith(notes: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  TextStyle? _headerStyle(ThemeData theme) =>
      theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.onSurface.withOpacity(0.5),
        letterSpacing: 0.5,
      );
}
