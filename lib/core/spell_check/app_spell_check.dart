import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:novident_spell_checker/novident_spell_checker.dart';

/// Configuración de corrección ortográfica en español para los campos de texto.
///
/// En Android/iOS/macOS usa el corrector nativo del sistema. En web y escritorio
/// (donde Flutter no tiene servicio nativo) usa [DictionarySpellCheckService]
/// con un diccionario local de 50,000 palabras en español.
abstract class AppSpellCheck {
  static SpellCheckConfiguration get configuration => SpellCheckConfiguration(
    spellCheckService: _service,
    misspelledTextStyle: TextField.materialMisspelledTextStyle,
    spellCheckSuggestionsToolbarBuilder: _suggestionsToolbarBuilder,
  );

  static Widget _suggestionsToolbarBuilder(
    BuildContext context,
    EditableTextState editableTextState,
  ) {
    return SpellCheckSuggestionsToolbar.editableText(
      editableTextState: editableTextState,
    );
  }

  static SpellCheckService get _service {
    if (kIsWeb) return DictionarySpellCheckService.instance;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return DefaultSpellCheckService();
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return DictionarySpellCheckService.instance;
    }
  }

  /// Menú contextual que antepone las sugerencias de corrección a las acciones
  /// habituales (cortar, copiar, pegar, seleccionar todo).
  static Widget contextMenuBuilder(
    BuildContext context,
    EditableTextState editableTextState,
  ) {
    final items = <ContextMenuButtonItem>[];
    final value = editableTextState.currentTextEditingValue;
    final span = editableTextState.findSuggestionSpanAtCursorIndex(
      value.selection.baseOffset,
    );

    if (span != null) {
      for (final suggestion in span.suggestions.take(3)) {
        items.add(
          ContextMenuButtonItem(
            label: suggestion,
            onPressed: () {
              if (!editableTextState.mounted) return;
              editableTextState.hideToolbar();
              editableTextState.userUpdateTextEditingValue(
                value.replaced(span.range, suggestion),
                SelectionChangedCause.toolbar,
              );
            },
          ),
        );
      }
    }

    if (items.isEmpty &&
        SystemContextMenu.isSupportedByField(editableTextState)) {
      return SystemContextMenu.editableText(
        editableTextState: editableTextState,
      );
    }

    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: editableTextState.contextMenuAnchors,
      buttonItems: [...items, ...editableTextState.contextMenuButtonItems],
    );
  }
}

/// Servicio de [SpellCheckService] offline basado en un diccionario de
/// frecuencia del español (hermitdave/FrequencyWords, licencia MIT).
class DictionarySpellCheckService extends SpellCheckService {
  DictionarySpellCheckService._();

  static final instance = DictionarySpellCheckService._();

  static const _assetPath = 'assets/dictionaries/es_50k.txt';
  static final _wordRegex = RegExp(
    r"[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]+(?:['’\-][A-Za-zÁÉÍÓÚÜÑáéíóúüñ]+)*",
  );
  static final _separatorRegex = RegExp(r"['’\-]");
  static final _urlOrEmailRegex = RegExp(
    r'(https?://\S+|www\.\S+|[\w.+-]+@[\w-]+\.[\w.-]+)',
  );

  SymSpellEx? _speller;
  Future<SymSpellEx>? _loading;

  Future<SymSpellEx> _ensureInitialized() {
    if (_speller != null) return Future.value(_speller);
    return _loading ??= _load();
  }

  Future<SymSpellEx> _load() async {
    final content = await rootBundle.loadString(_assetPath);
    final dictionary = Dictionary.fromLines(
      const LineSplitter().convert(content),
    );
    final speller = SymSpellEx(
      MemoryStore(),
      maxDistance: 1,
      maxSuggestions: 4,
    )..initialize();
    speller.trainDictionary(dictionary, Languages.spanish);
    _speller = speller;
    return speller;
  }

  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(
    Locale locale,
    String text,
  ) async {
    if (text.isEmpty) return const [];

    final speller = await _ensureInitialized();
    final spans = <SuggestionSpan>[];
    final ignoredRanges = _urlOrEmailRegex
        .allMatches(text)
        .map((m) => TextRange(start: m.start, end: m.end))
        .toList();

    for (final match in _wordRegex.allMatches(text)) {
      final overlapsIgnored = ignoredRanges.any(
        (r) => match.start < r.end && match.end > r.start,
      );
      if (overlapsIgnored) continue;

      final word = match.group(0)!;
      if (word.length < 2) continue;

      final lower = word.toLowerCase();
      if (speller.hasTerm(lower, Languages.spanish)) continue;

      final parts = lower.split(_separatorRegex);
      if (parts.length > 1 &&
          parts.every((p) => speller.hasTerm(p, Languages.spanish))) {
        continue;
      }

      final suggestions = speller
          .lookup(lower, language: Languages.spanish)
          .map((s) => s.suggestion)
          .whereType<String>()
          .toList();

      spans.add(
        SuggestionSpan(
          TextRange(start: match.start, end: match.end),
          suggestions,
        ),
      );
    }

    return spans;
  }
}
