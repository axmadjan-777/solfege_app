import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'coach_catalog.dart';
import 'coach_controller.dart';

class CoachScope extends InheritedNotifier<CoachController> {
  const CoachScope({
    super.key,
    required CoachController controller,
    required super.child,
  }) : super(notifier: controller);

  static CoachController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<CoachScope>()?.notifier;
  }
}

class CoachTarget extends StatefulWidget {
  const CoachTarget({super.key, required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  State<CoachTarget> createState() => _CoachTargetState();
}

class _CoachTargetState extends State<CoachTarget> {
  final _key = GlobalKey();
  CoachController? _coach;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = CoachScope.maybeOf(context);
    if (!identical(next, _coach)) {
      _coach?.unregister(widget.id, _key);
      _coach = next;
    }
    _coach?.register(widget.id, _key);
  }

  @override
  void dispose() {
    _coach?.unregister(widget.id, _key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(key: _key, child: widget.child);
  }
}

extension CoachTargets on CoachController {
  static final _keys = Expando<Map<String, GlobalKey>>();

  Map<String, GlobalKey> get _registry => _keys[this] ??= <String, GlobalKey>{};

  void register(String id, GlobalKey key) {
    _registry[id] = key;
  }

  void unregister(String id, GlobalKey key) {
    if (_registry[id] == key) _registry.remove(id);
  }

  Rect? targetRect(String? id) {
    if (id == null) return null;
    final context = _registry[id]?.currentContext;
    final box = context?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

/// Затемнение с отверстием вокруг текущей цели. Нажатие проходит в саму кнопку.
class CoachOverlay extends StatefulWidget {
  const CoachOverlay({
    super.key,
    required this.child,
    required this.navigatorKey,
  });

  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  State<CoachOverlay> createState() => _CoachOverlayState();
}

class _CoachOverlayState extends State<CoachOverlay> {
  CoachController? _coach;
  Rect? _hole;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = CoachScope.maybeOf(context);
    if (!identical(next, _coach)) {
      _coach?.removeListener(_sync);
      _coach = next;
      _coach?.addListener(_sync);
      _coach?.onPopRoute = _pop;
    }
  }

  @override
  void dispose() {
    if (_coach?.onPopRoute == _pop) _coach?.onPopRoute = null;
    _coach?.removeListener(_sync);
    super.dispose();
  }

  void _pop() {
    final navigator = widget.navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) navigator.pop();
  }

  void _sync() {
    if (!mounted) return;
    setState(() {});
    _measureSoon();
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _measureSoon();
    });
  }

  void _measureSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final next = _readHole();
      if (next == _hole) return;
      setState(() => _hole = next);
    });
  }

  Rect? _readHole() {
    final coach = _coach;
    final global = coach?.targetRect(coach.step?.targetId);
    if (global == null) return null;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return global;
    return box.globalToLocal(global.topLeft) & global.size;
  }

  @override
  Widget build(BuildContext context) {
    final coach = _coach;
    final step = coach?.step;
    final inline = coach?.inLesson == true;
    return Column(verticalDirection: VerticalDirection.up, children: [
      Expanded(
          key: const ValueKey("coach-content"),
          child: Stack(
            children: [
              widget.child,
              if (!inline && coach != null && step != null)
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size =
                          Size(constraints.maxWidth, constraints.maxHeight);
                      _measureSoon();
                      final clipped =
                          _hole?.inflate(8).intersect(Offset.zero & size);
                      final hole =
                          clipped == null || clipped.isEmpty ? null : clipped;
                      return Stack(
                        children: [
                          if (hole != null) ..._dim(size, hole),
                          if (hole != null)
                            Positioned.fromRect(
                              rect: hole,
                              child: const IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    border: Border.fromBorderSide(
                                      BorderSide(
                                          color: AppColors.primary, width: 2),
                                    ),
                                    borderRadius:
                                        BorderRadius.all(Radius.circular(16)),
                                  ),
                                ),
                              ),
                            ),
                          _card(size, hole, step, coach),
                        ],
                      );
                    },
                  ),
                ),
            ],
          )),
      if (inline && step != null && coach != null)
        _lessonHint(context, step, coach),
    ]);
  }

  Widget _lessonHint(
      BuildContext context, CoachStep step, CoachController coach) {
    final size = MediaQuery.sizeOf(context);
    return Material(
        color: AppColors.surface,
        child: SafeArea(
            bottom: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: size.height * .29),
              child: SingleChildScrollView(
                key: ValueKey(step.action),
                padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                child: Row(children: [
                  Expanded(
                      child: Semantics(
                          liveRegion: true,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    'Шаг ${coach.index + 1} из ${coach.steps.length} · ${step.title}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(color: AppColors.primary)),
                                const SizedBox(height: 3),
                                Text(step.body,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium),
                              ]))),
                  Semantics(
                      label: 'Пропустить',
                      child: IconButton(
                          onPressed: coach.skip,
                          icon: const Icon(Icons.close_rounded))),
                ]),
              ),
            )));
  }

  List<Widget> _dim(Size size, Rect hole) {
    final bars = [
      Rect.fromLTWH(0, 0, size.width, hole.top),
      Rect.fromLTWH(0, hole.top, hole.left, hole.height),
      Rect.fromLTWH(hole.right, hole.top, size.width - hole.right, hole.height),
      Rect.fromLTWH(0, hole.bottom, size.width, size.height - hole.bottom),
    ];
    return [
      for (final rect in bars)
        if (rect.width > 0 && rect.height > 0)
          Positioned.fromRect(
            rect: rect,
            child: GestureDetector(
              onTap: () {},
              behavior: HitTestBehavior.opaque,
              child: const ColoredBox(color: Color(0xAA080918)),
            ),
          ),
    ];
  }

  Widget _card(Size size, Rect? hole, CoachStep step, CoachController coach) {
    final padding = MediaQuery.paddingOf(context);
    final top = padding.top + 16;
    final bottom = padding.bottom + 16;
    final atBottom = hole == null || hole.center.dy < size.height * .5;
    final room = atBottom
        ? size.height - bottom - (hole?.bottom ?? top)
        : hole.top - top;
    final index = coach.index + 1;
    return Positioned(
      left: 16,
      right: 16,
      top: atBottom ? null : top,
      bottom: atBottom ? bottom : null,
      child: Material(
        key: const Key('coach-card'),
        color: AppColors.surface,
        elevation: 8,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.border)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: (room - 10).clamp(96.0, double.infinity)),
          child: SingleChildScrollView(
            key: ValueKey(index),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(
                    value: index / coach.steps.length,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 12),
                Text('Шаг $index из ${coach.steps.length}',
                    style: const TextStyle(
                        color: AppColors.primary, fontSize: 13)),
                const SizedBox(height: 4),
                Text(step.title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(step.body, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                        onPressed: coach.skip, child: const Text('Пропустить')),
                    if (!step.waitsForAction)
                      FilledButton(
                        key: const Key('coach-next'),
                        onPressed: coach.advance,
                        child: Text(step.primary),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
