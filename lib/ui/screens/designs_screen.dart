import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/rupees.dart';
import '../../data/models.dart';
import '../../l10n/msg.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/garment_glyph.dart';
import '../widgets/measure_label.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';
import 'number_entry_screen.dart';

/// A stored picture, or a drawing of the garment when there is none.
class DesignPicture extends StatelessWidget {
  const DesignPicture({
    super.key,
    required this.fileName,
    required this.garment,
    required this.height,
  });
  final String? fileName;
  final Garment garment;
  final double height;

  @override
  Widget build(BuildContext context) {
    final glyph = SizedBox(
      height: height,
      child: Center(
        child: GarmentGlyph(code: garment.code, size: height * .7),
      ),
    );
    final name = fileName;
    if (name == null) return glyph;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.file(
        AppScope.of(context).photoStore.file(name),
        height: height,
        width: double.infinity,
        fit: BoxFit.contain,
        cacheHeight: (height * MediaQuery.devicePixelRatioOf(context)).round(),
        errorBuilder: (_, _, _) => glyph,
      ),
    );
  }
}

/// The shop's own designs. With [pick] a tap chooses one for an order.
class DesignsScreen extends StatefulWidget {
  const DesignsScreen({super.key, this.pick});

  /// Only designs of this garment are offered.
  final Garment? pick;

  @override
  State<DesignsScreen> createState() => _DesignsScreenState();
}

class _DesignsScreenState extends State<DesignsScreen> {
  List<Design>? _designs;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final all = await AppScope.read(context).designs.all();
    if (!mounted) return;
    setState(() {
      _designs = [
        for (final d in all)
          if (widget.pick == null || d.garment.id == widget.pick!.id) d,
      ];
    });
  }

  Future<void> _edit([Design? design]) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DesignEditScreen(design: design, garment: widget.pick),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final designs = _designs;
    final picking = widget.pick != null;
    return PageFrame(
      lazy: true,
      body: [
        Heading(context.t(picking ? T.pickDesign : T.designs)),
        if (designs != null && designs.isEmpty)
          Words(context.t(T.noDesigns), style: AppText.label),
        for (final d in designs ?? const <Design>[])
          FabricCard(
            key: ValueKey(d.id),
            onTap: () => picking ? Navigator.pop(context, d) : _edit(d),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DesignPicture(
                  fileName: d.fileName,
                  garment: d.garment,
                  height: 190,
                ),
                const SizedBox(height: 8),
                Words(d.name, style: AppText.label.copyWith(fontSize: 26)),
                Words(
                  [
                    d.garment.name(context.lang),
                    if (d.priceRupees != null) Rupees.format(d.priceRupees!),
                  ].join(' – '),
                  style: AppText.label,
                ),
              ],
            ),
          ),
      ],
      bottom: [
        TailorButton(
          icon: Icons.add_photo_alternate_rounded,
          label: context.t(T.addDesign),
          look: ButtonLook.primary,
          onPressed: _edit,
        ),
      ],
    );
  }
}

/// Adds or changes one design.
class DesignEditScreen extends StatefulWidget {
  const DesignEditScreen({super.key, this.design, this.garment});
  final Design? design;
  final Garment? garment;

  @override
  State<DesignEditScreen> createState() => _DesignEditScreenState();
}

class _DesignEditScreenState extends State<DesignEditScreen> {
  late final _name = TextEditingController(text: widget.design?.name);
  late Garment? _garment = widget.design?.garment ?? widget.garment;
  late int? _price = widget.design?.priceRupees;
  late String? _file = widget.design?.fileName;
  List<Garment> _garments = const [];
  Msg? _problem;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(() async {
      final garments = await AppScope.read(context).catalog.garments();
      if (mounted) {
        setState(() {
          _garments = garments;
          _garment ??= garments.first;
        });
      }
    }());
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _photo({required bool camera}) async {
    final app = AppScope.read(context);
    try {
      final path = await app.photoSource.pick(camera: camera);
      if (path == null) return;
      final name = await app.photoStore.add(path);
      if (mounted) {
        setState(() {
          _file = name;
          _problem = null;
        });
      }
    } on Object catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
      if (mounted) setState(() => _problem = T.photoFailed);
    }
  }

  Future<void> _askPrice() async {
    final text = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => NumberEntryScreen.money(
          title: T.askPrice,
          initial: '${_price ?? ''}',
        ),
      ),
    );
    if (text != null && mounted) setState(() => _price = int.parse(text));
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _problem = T.designNameNeeded);
      return;
    }
    setState(() => _busy = true);
    final app = AppScope.read(context);
    try {
      await app.designs.save(
        id: widget.design?.id,
        name: _name.text,
        garment: _garment!,
        priceRupees: _price,
        fileName: _file,
      );
    } on Object catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = T.saveFailed;
        });
      }
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final app = AppScope.read(context);
    final yes = await askToConfirm(
      context,
      question: context.t(T.deleteDesign),
      action: context.t(T.remove),
      icon: Icons.delete_rounded,
      cancel: context.t(T.keep),
    );
    if (!yes) return;
    await app.designs.delete(widget.design!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final garment = _garment;
    if (garment == null) return const PageFrame(body: []);
    return PageFrame(
      headerAction: widget.design == null
          ? null
          : HeaderButton(
              icon: Icons.delete_rounded,
              label: context.t(T.remove),
              onPressed: _delete,
            ),
      body: [
        Heading(context.t(widget.design == null ? T.addDesign : T.change)),
        if (_problem case final p?) NoticeCard(context.t(p)),
        FabricCard(
          child: DesignPicture(fileName: _file, garment: garment, height: 200),
        ),
        TailorButton(
          icon: Icons.photo_camera_rounded,
          label: context.t(T.camera),
          onPressed: () => _photo(camera: true),
        ),
        TailorButton(
          icon: Icons.photo_library_rounded,
          label: context.t(T.gallery),
          look: ButtonLook.plain,
          onPressed: () => _photo(camera: false),
        ),
        FabricCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: TextField(
            controller: _name,
            style: AppText.label.copyWith(fontSize: 26),
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              border: InputBorder.none,
              maintainHintSize: false,
              hint: Words(
                context.t(T.designName),
                style: AppText.body.copyWith(color: AppColors.inkSoft),
              ),
              icon: const Icon(
                Icons.edit_rounded,
                size: 30,
                color: AppColors.maroon,
              ),
            ),
          ),
        ),
        InfoLabel(
          icon: Icons.sell_rounded,
          label: context.t(T.priceLabel),
          value: _price == null
              ? context.t(T.setPrice)
              : Rupees.format(_price!),
          onTap: _askPrice,
        ),
        Words(context.t(T.garmentLabel), style: AppText.label),
        for (final g in _garments)
          Semantics(
            selected: g.id == garment.id,
            child: TailorButton(
              icon: g.id == garment.id
                  ? Icons.check_circle_rounded
                  : Icons.circle_outlined,
              label: g.name(context.lang),
              look: g.id == garment.id
                  ? ButtonLook.secondary
                  : ButtonLook.plain,
              onPressed: () => setState(() => _garment = g),
            ),
          ),
      ],
      bottom: [
        TailorButton(
          icon: Icons.check_rounded,
          label: context.t(T.save),
          look: ButtonLook.primary,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }
}
