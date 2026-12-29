import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../config/app_config.dart';
import '../../core/eighths.dart';
import '../../data/models.dart';
import '../../l10n/texts.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/fabric.dart';
import '../widgets/number_stepper.dart';
import '../widgets/page_frame.dart';
import '../widgets/words.dart';
import 'text_entry_screen.dart';

/// Which measurements each garment has.
class FieldsScreen extends StatefulWidget {
  const FieldsScreen({super.key});

  @override
  State<FieldsScreen> createState() => _FieldsScreenState();
}

class _FieldsScreenState extends State<FieldsScreen> {
  List<Garment> _garments = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final g = await AppScope.read(context).catalog.allGarments();
    if (mounted) setState(() => _garments = g);
  }

  Future<R?> _open<R>(Widget screen) async {
    final result = await Navigator.of(context)
        .push<R>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _load();
    return result;
  }

  Future<void> _add(Garment g) async {
    final catalog = AppScope.read(context).catalog;
    final name = await _open<String>(
      const TextEntryScreen(title: T.newField, help: T.newFieldHelp),
    );
    if (name == null) return;
    await catalog.addField(g, name);
    if (mounted) await _load();
  }

  Future<void> _rename(Garment g) async {
    final app = AppScope.read(context);
    final name = await _open<String>(
      TextEntryScreen(title: T.changeName, initial: g.name(app.lang)),
    );
    if (name == null) return;
    await app.catalog.renameGarment(g.id, name, app.lang);
    if (mounted) await _load();
  }

  Future<void> _setActive(Garment g, bool active) async {
    await AppScope.read(context).catalog.setGarmentActive(g.id, active: active);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    return PageFrame(
      lazy: true,
      body: [
        Heading(context.t(T.editFields)),
        for (final g in _garments) ...[
          Heading(g.name(lang)),
          TailorButton(
            icon: Icons.edit_rounded,
            label: context.t(T.changeName),
            look: ButtonLook.plain,
            onPressed: () => _rename(g),
          ),
          if (!g.active || _garments.where((x) => x.active).length > 1)
            TailorButton(
              icon: g.active
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              label: context.t(g.active ? T.hideGarment : T.showGarment),
              look: ButtonLook.plain,
              onPressed: () => _setActive(g, !g.active),
            ),
          for (final f in g.fields)
            FabricCard(
              key: ValueKey(f.id),
              color: f.active ? AppColors.cloth : const Color(0xFFEDE3D2),
              onTap: () => _open<void>(FieldEditScreen(garment: g, field: f)),
              child: Row(
                children: [
                  Icon(
                    f.active
                        ? Icons.edit_rounded
                        : Icons.visibility_off_rounded,
                    size: 30,
                    color: AppColors.maroon,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Words(f.name(lang), style: AppText.label),
                        Words(
                          f.active
                              ? '${Eighths.format(f.minEighths)} – '
                                    '${Eighths.format(f.maxEighths)} '
                                    '${context.t(T.inches)}'
                              : context.t(T.fieldOff),
                          style: AppText.body,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          TailorButton(
            icon: Icons.add_rounded,
            label: context.t(T.newField),
            onPressed: () => _add(g),
          ),
        ],
      ],
    );
  }
}

/// Name, usual range, place in the list, and whether it is used at all.
class FieldEditScreen extends StatefulWidget {
  const FieldEditScreen({
    super.key,
    required this.garment,
    required this.field,
  });
  final Garment garment;
  final MeasureField field;

  @override
  State<FieldEditScreen> createState() => _FieldEditScreenState();
}

class _FieldEditScreenState extends State<FieldEditScreen> {
  late Garment _garment = widget.garment;
  MeasureField get _field =>
      _garment.fields.firstWhere((f) => f.id == widget.field.id);

  Future<void> _change(Future<void> Function() write) async {
    final catalog = AppScope.read(context).catalog;
    await write();
    final all = await catalog.allGarments();
    if (mounted) {
      setState(() => _garment = all.firstWhere((g) => g.id == _garment.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final f = _field;
    final at = _garment.fields.indexOf(f);
    const one = Eighths.perInch;
    const most = AppConfig.tapeMaxInches * one;
    void range(int min, int max) =>
        _change(() => app.catalog.setFieldRange(f.id, min, max));
    return PageFrame(
      body: [
        Heading(f.name(context.lang)),
        TailorButton(
          icon: Icons.edit_rounded,
          label: context.t(T.changeName),
          onPressed: () async {
            final name = await Navigator.of(context).push<String>(
              MaterialPageRoute(
                builder: (_) => TextEntryScreen(
                  title: T.changeName,
                  initial: f.name(app.lang),
                ),
              ),
            );
            if (name != null && mounted) {
              await _change(
                () => app.catalog.renameField(f.id, name, app.lang),
              );
            }
          },
        ),
        Words(context.t(T.rangeHelp), style: AppText.body),
        NumberStepper(
          label: context.t(T.smallest),
          value: Eighths.format(f.minEighths),
          onLess: f.minEighths > one
              ? () => range(f.minEighths - one, f.maxEighths)
              : null,
          onMore: f.minEighths + one < f.maxEighths
              ? () => range(f.minEighths + one, f.maxEighths)
              : null,
        ),
        NumberStepper(
          label: context.t(T.largest),
          value: Eighths.format(f.maxEighths),
          onLess: f.maxEighths - one > f.minEighths
              ? () => range(f.minEighths, f.maxEighths - one)
              : null,
          onMore: f.maxEighths + one <= most
              ? () => range(f.minEighths, f.maxEighths + one)
              : null,
        ),
        TailorButton(
          icon: Icons.arrow_upward_rounded,
          label: '${context.t(T.moveUp)} (${at + 1})',
          onPressed: at == 0
              ? null
              : () => _change(() => app.catalog.moveFieldUp(_garment, f)),
        ),
        TailorButton(
          icon: f.active
              ? Icons.visibility_off_rounded
              : Icons.visibility_rounded,
          label: context.t(f.active ? T.turnOff : T.turnOn),
          look: ButtonLook.plain,
          onPressed: () => _change(
            () => app.catalog.setFieldActive(f.id, active: !f.active),
          ),
        ),
      ],
    );
  }
}
