import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../core/gif/edit_state.dart';
import '../../core/gif/gif_document.dart';
import '../../core/gif/gif_frame.dart';
import '../../core/gif/tools.dart';

export '../../core/gif/tools.dart' show EditorTool, MoreTool, ToolTarget;

/// Holds the document, the selection, playback and the undo history for one
/// editing session. Every mutation goes through [_apply], which is what makes
/// undo/redo reliable.
class EditorController extends ChangeNotifier {
  EditorController({required GifDocument document, required TickerProvider vsync})
    // ignore: prefer_initializing_formals
    : _document = document {
    _ticker = vsync.createTicker(_onTick);
    if (_document.frames.length > 1) play();
  }

  GifDocument _document;
  late final Ticker _ticker;
  final List<GifDocument> _undo = <GifDocument>[];
  final List<GifDocument> _redo = <GifDocument>[];

  EditorTool _tool = EditorTool.frames;
  int _selectedFrame = 0;
  final Set<String> _multiSelection = <String>{};
  bool _multiSelect = false;
  String? _selectedTextId;
  bool _playing = false;
  int _positionMs = 0;
  Duration _lastTick = Duration.zero;
  bool _dirty = false;

  GifDocument get document => _document;
  EditorTool get tool => _tool;
  int get selectedFrame => math.min(_selectedFrame, math.max(0, _document.frames.length - 1));
  bool get multiSelect => _multiSelect;
  Set<String> get multiSelection => _multiSelection;
  String? get selectedTextId => _selectedTextId;
  TextOverlay? get selectedText => _document.texts.cast<TextOverlay?>().firstWhere(
    (TextOverlay? t) => t?.id == _selectedTextId,
    orElse: () => null,
  );
  bool get playing => _playing;
  int get positionMs => _positionMs;
  int get durationMs => math.max(1, _document.outputDurationMs);
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// True once anything has been edited — used to warn before leaving.
  bool get dirty => _dirty;

  /// Frame currently on screen: the selection when paused, the playhead's
  /// frame while playing.
  int get displayFrame => _playing ? _document.outputFrameIndexAt(_positionMs) : selectedFrame;

  @override
  void dispose() {
    _ticker.dispose();
    // Frame images are intentionally not disposed here: the undo stack and the
    // create screens can still reference them, and Flutter's image finalizer
    // releases the pixels once nothing points at them.
    super.dispose();
  }

  // ------------------------------------------------------------------ history

  void _apply(GifDocument next, {bool history = true}) {
    if (history) {
      _undo.add(_document);
      if (_undo.length > 40) _undo.removeAt(0);
      _redo.clear();
      _dirty = true;
    }
    _document = next;
    _clampSelection();
    notifyListeners();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_document);
    _document = _undo.removeLast();
    _clampSelection();
    notifyListeners();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_document);
    _document = _redo.removeLast();
    _clampSelection();
    notifyListeners();
  }

  void _clampSelection() {
    if (_document.frames.isEmpty) return;
    _selectedFrame = _selectedFrame.clamp(0, _document.frames.length - 1);
    _positionMs = _positionMs.clamp(0, durationMs);
    _multiSelection.retainWhere((String id) => _document.frames.any((GifFrame f) => f.id == id));
    if (_selectedTextId != null &&
        !_document.texts.any((TextOverlay t) => t.id == _selectedTextId)) {
      _selectedTextId = null;
    }
  }

  // ---------------------------------------------------------------- selection

  void selectTool(EditorTool next) {
    if (_tool == next) return;
    _tool = next;
    if (next != EditorTool.frames) pause();
    if (next == EditorTool.text) {
      _selectedTextId ??= _document.texts.isEmpty ? null : _document.texts.last.id;
    }
    notifyListeners();
  }

  void selectFrame(int index) {
    if (_document.frames.isEmpty) return;
    _selectedFrame = index.clamp(0, _document.frames.length - 1);
    if (_multiSelect) {
      final String id = _document.frames[_selectedFrame].id;
      if (!_multiSelection.remove(id)) _multiSelection.add(id);
    } else {
      pause();
      _positionMs = _document.outputFrameStartMs(_selectedFrame);
    }
    notifyListeners();
  }

  void setMultiSelect(bool value) {
    _multiSelect = value;
    _multiSelection.clear();
    if (value && _document.frames.isNotEmpty) {
      _multiSelection.add(_document.frames[selectedFrame].id);
    }
    notifyListeners();
  }

  void selectText(String? id) {
    _selectedTextId = id;
    notifyListeners();
  }

  /// Indices the frame tools should act on.
  List<int> get targetFrames {
    if (_multiSelect && _multiSelection.isNotEmpty) {
      return <int>[
        for (int i = 0; i < _document.frames.length; i++)
          if (_multiSelection.contains(_document.frames[i].id)) i,
      ];
    }
    return <int>[selectedFrame];
  }

  // ----------------------------------------------------------------- playback

  void play() {
    if (_playing || _document.frames.length < 2) return;
    _playing = true;
    _lastTick = Duration.zero;
    _ticker.start();
    notifyListeners();
  }

  void pause() {
    if (!_playing) return;
    _playing = false;
    _ticker.stop();
    _selectedFrame = _document.outputFrameIndexAt(_positionMs);
    notifyListeners();
  }

  void togglePlay() => _playing ? pause() : play();

  void seek(int ms) {
    _positionMs = ms.clamp(0, durationMs);
    _selectedFrame = _document.outputFrameIndexAt(_positionMs);
    notifyListeners();
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final int delta = (elapsed - _lastTick).inMilliseconds;
    _lastTick = elapsed;
    if (delta <= 0) return;
    _positionMs = (_positionMs + delta) % durationMs;
    notifyListeners();
  }

  // ------------------------------------------------------------- frame tools

  void addFrames(List<GifFrame> frames) {
    if (frames.isEmpty) return;
    final List<GifFrame> next = List<GifFrame>.of(_document.frames);
    next.insertAll((selectedFrame + 1).clamp(0, next.length), frames);
    _apply(_document.copyWith(frames: next));
    _selectedFrame = math.min(_selectedFrame + frames.length, next.length - 1);
  }

  void duplicateSelected() {
    final List<int> targets = targetFrames;
    if (targets.isEmpty) return;
    final List<GifFrame> next = List<GifFrame>.of(_document.frames);
    for (final int index in targets.reversed) {
      final GifFrame frame = _document.frames[index];
      next.insert(index + 1, frame.copyWith(id: FrameLoader.nextId()));
    }
    _apply(_document.copyWith(frames: next));
  }

  void deleteSelected() {
    final List<int> targets = targetFrames;
    if (targets.isEmpty || _document.frames.length - targets.length < 1) return;
    final Set<int> drop = targets.toSet();
    final List<GifFrame> next = <GifFrame>[
      for (int i = 0; i < _document.frames.length; i++)
        if (!drop.contains(i)) _document.frames[i],
    ];
    _multiSelection.clear();
    _apply(_document.copyWith(frames: next));
  }

  void setFrameDuration(int ms, {bool history = true}) {
    final Set<int> targets = targetFrames.toSet();
    final List<GifFrame> next = <GifFrame>[
      for (int i = 0; i < _document.frames.length; i++)
        if (targets.contains(i))
          _document.frames[i].copyWith(durationMs: ms.clamp(20, 4000))
        else
          _document.frames[i],
    ];
    _apply(_document.copyWith(frames: next), history: history);
  }

  void reverseFrames() {
    _apply(_document.copyWith(frames: _document.frames.reversed.toList()));
  }

  void boomerang() {
    if (_document.frames.length < 2) return;
    final List<GifFrame> middle = _document.frames
        .sublist(1, _document.frames.length - 1)
        .reversed
        .map((GifFrame f) => f.copyWith(id: FrameLoader.nextId()))
        .toList();
    _apply(_document.copyWith(frames: <GifFrame>[..._document.frames, ...middle]));
  }

  // -------------------------------------------------------------------- edits

  void updateCrop(CropSettings crop, {bool history = true}) =>
      _apply(_document.copyWith(crop: crop), history: history);

  void rotate(int quarters) => updateCrop(
    _document.crop.copyWith(quarterTurns: (_document.crop.quarterTurns + quarters) % 4),
  );

  void flip({bool horizontal = false}) => updateCrop(
    horizontal
        ? _document.crop.copyWith(flipH: !_document.crop.flipH)
        : _document.crop.copyWith(flipV: !_document.crop.flipV),
  );

  void resetCrop() => updateCrop(const CropSettings());

  void setSpeed(double factor, {bool history = true}) => _apply(
    _document.copyWith(speed: SpeedSettings(factor: factor.clamp(0.25, 4))),
    history: history,
  );

  void setEffect(EffectSettings effect, {bool history = true}) =>
      _apply(_document.copyWith(effect: effect), history: history);

  void setOutput(OutputSettings output, {bool history = true}) =>
      _apply(_document.copyWith(output: output), history: history);

  void rename(String name) =>
      _apply(_document.copyWith(name: name.trim().isEmpty ? _document.name : name.trim()));

  // --------------------------------------------------------------------- text

  void addText() {
    final TextOverlay overlay = TextOverlay(
      id: 't${DateTime.now().microsecondsSinceEpoch}',
      text: 'EXPLORE',
      center: const Offset(0.5, 0.42),
      appearFromMs: 0,
      appearToMs: durationMs,
    );
    _apply(_document.copyWith(texts: <TextOverlay>[..._document.texts, overlay]));
    _selectedTextId = overlay.id;
  }

  void updateText(TextOverlay overlay, {bool history = true}) {
    _apply(
      _document.copyWith(
        texts: _document.texts
            .map((TextOverlay t) => t.id == overlay.id ? overlay : t)
            .toList(growable: false),
      ),
      history: history,
    );
  }

  void removeText(String id) {
    _apply(
      _document.copyWith(
        texts: _document.texts.where((TextOverlay t) => t.id != id).toList(growable: false),
      ),
    );
    if (_selectedTextId == id) _selectedTextId = null;
  }
}
