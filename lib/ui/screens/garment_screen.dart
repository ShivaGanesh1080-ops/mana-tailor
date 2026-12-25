import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../data/models.dart';
import '../../l10n/msg.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/garment_figure.dart';
import '../widgets/measure_label.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';
import 'measure_editing.dart';

/// The order's garment as a drawing, front and back, with every value where
/// it is measured. A picture only, never a cutting pattern.
class GarmentScreen extends StatefulWidget {
  const GarmentScreen({super.key, required this.orderId});
  final String orderId;

  @override
  State<GarmentScreen> createState() => _GarmentScreenState();
}

class _GarmentScreenState extends State<GarmentScreen> {
  OrderDetails? _details;
  var _view = GarmentView.front;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final d = await AppScope.read(context).orders.details(widget.orderId);
    if (mounted) setState(() => _details = d);
  }

  Future<void> _measure(MeasureField field) async {
    final changed = await editMeasure(
      context,
      widget.orderId,
      field,
      _details!.values[field.code],
    );
    if (changed && mounted) await _load();
  }

  Future<void> _pickStyle(
    Msg title,
    Map<String, Msg> options,
    GarmentStyle Function(String code) apply,
  ) async {
    final d = _details!;
    final orders = AppScope.read(context).orders;
    final view = _view;
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _StylePicker(
          title: title,
          options: options,
          garment: d.summary.garment,
          view: view,
          apply: apply,
        ),
      ),
    );
    if (code == null) return;
    await orders.setStyle(widget.orderId, apply(code));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _details;
    if (d == null) return const PageFrame(body: []);
    final g = d.summary.garment;
    final style = d.style;
    final dress = g.code == 'punjabi_dress';
    final back = _view == GarmentView.back;
    final necks = back ? backNecks : frontNecks;
    final neck = (back ? style.neckBack : style.neckFront) ?? 'round';
    return PageFrame(
      body: [
        Heading('${d.summary.customer.name} – ${g.name(context.lang)}'),
        NoticeCard(context.t(T.onlyPicture), kind: NoticeKind.info),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final v in viewsOf(g))
              Semantics(
                selected: v == _view,
                child: TailorButton(
                  expand: false,
                  narrow: true,
                  icon: v == _view
                      ? Icons.check_circle_rounded
                      : Icons.checkroom_rounded,
                  label: context.t(switch (v) {
                    GarmentView.front => T.viewFront,
                    GarmentView.back => T.viewBack,
                    GarmentView.pant => T.viewPant,
                  }),
                  look: v == _view ? ButtonLook.secondary : ButtonLook.plain,
                  onPressed: () => setState(() => _view = v),
                ),
              ),
          ],
        ),
        GarmentFigure(
          garment: g,
          view: _view,
          style: style,
          values: d.values,
          onTap: _measure,
        ),
        Words(
          context.t(T.tapNumber),
          style: AppText.body.copyWith(color: AppColors.inkSoft),
          textAlign: TextAlign.center,
        ),
        if (_view != GarmentView.pant) ...[
          InfoLabel(
            icon: Icons.brush_rounded,
            label: context.t(T.neckShape),
            value: context.t(necks[neck] ?? T.neckRound),
            onTap: () => _pickStyle(
              T.neckShape,
              necks,
              (code) => GarmentStyle(
                neckFront: back ? style.neckFront : code,
                neckBack: back ? code : style.neckBack,
                sleeve: style.sleeve,
              ),
            ),
          ),
          InfoLabel(
            icon: Icons.brush_rounded,
            label: context.t(T.sleeveShape),
            value: context.t(
              sleeves[style.sleeve ?? usualSleeve(dress)] ?? T.sleeveShort,
            ),
            onTap: () => _pickStyle(
              T.sleeveShape,
              sleeves,
              (code) => GarmentStyle(
                neckFront: style.neckFront,
                neckBack: style.neckBack,
                sleeve: code,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StylePicker extends StatelessWidget {
  const _StylePicker({
    required this.title,
    required this.options,
    required this.garment,
    required this.view,
    required this.apply,
  });
  final Msg title;
  final Map<String, Msg> options;
  final Garment garment;
  final GarmentView view;
  final GarmentStyle Function(String code) apply;

  @override
  Widget build(BuildContext context) => PageFrame(
    lazy: true,
    body: [
      Heading(context.t(title)),
      for (final MapEntry(key: code, value: name) in options.entries)
        FabricCard(
          onTap: () => Navigator.pop(context, code),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                child: GarmentFigure(
                  garment: garment,
                  view: view,
                  style: apply(code),
                  animate: false,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Words(
                  context.t(name),
                  style: AppText.label.copyWith(fontSize: 26),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
