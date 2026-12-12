import 'package:material_ui/material_ui.dart';

import '../../../services/reader_background_textures.dart';
import '../../../services/reader_device.dart';
import '../../../services/reader_preferences.dart';
import '../reader_numeric_control.dart';
import '../reader_theme.dart';
import 'reader_texture_gallery.dart';

class ReaderStyleColorRow extends StatelessWidget {
  const ReaderStyleColorRow({
    super.key,
    required this.label,
    required this.raw,
    required this.onChanged,
    this.allowFollow = false,
  });
  final String label;
  final Object? raw;
  final bool allowFollow;
  final ValueChanged<Object> onChanged;
  @override
  Widget build(BuildContext context) {
    final color = readerStyleColor(raw, zeroIsUnset: allowFollow);
    return ListTile(
      title: Text(label),
      subtitle: Text(
        color == null
            ? '跟随正文'
            : '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}',
      ),
      trailing: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      onTap: () async {
        final controller = TextEditingController(
          text: color == null
              ? ''
              : '#${color.toARGB32().toRadixString(16).padLeft(8, '0')}',
        );
        final result = await showDialog<Object>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(label),
            content: TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: '#RRGGBB 或 #AARRGGBB',
              ),
            ),
            actions: [
              if (allowFollow)
                TextButton(
                  onPressed: () => Navigator.pop(context, 0),
                  child: const Text('跟随正文'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () {
                  if (readerStyleColor(controller.text) != null) {
                    Navigator.pop(context, controller.text.trim());
                  }
                },
                child: const Text('确定'),
              ),
            ],
          ),
        );
        controller.dispose();
        if (result != null) onChanged(result);
      },
    );
  }
}

class ReaderStyleColors extends StatefulWidget {
  const ReaderStyleColors({
    super.key,
    required this.value,
    required this.onChanged,
    this.onPickImage,
    this.backgroundLocked = false,
  });
  final ReaderPreferences value;
  final ValueChanged<ReaderPreferences> onChanged;
  final Future<ReaderBackgroundImage?> Function()? onPickImage;
  final bool backgroundLocked;
  @override
  State<ReaderStyleColors> createState() => _ReaderStyleColorsState();
}

class _ReaderStyleColorsState extends State<ReaderStyleColors> {
  late String _suffix = widget.value.styleModeSuffix;
  void _update(
    Map<String, dynamic> changes, {
    bool clearUseCustomImage = false,
  }) => widget.onChanged(
    widget.value.copyWith(
      useCustomImage: clearUseCustomImage ? false : null,
      style: widget.value.style.update(changes),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final style = widget.value.style;
    final isEinkSlot = _suffix == 'EInk';
    final bgType = style.integer('bgType$_suffix');
    final bgStr = style.text('bgStr$_suffix');
    final bgSubtitle = isEinkSlot
        ? '墨水屏固定纯白，绕过背景图'
        : bgType == 1
        ? '内置纹理：${ReaderBackgroundTextures.find(bgStr)?.label ?? bgStr}'
        : bgType > 0
        ? bgStr
        : '未选择';
    return Column(
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final mode in const {
              '': '日间',
              'Night': '夜间',
              'EInk': '墨水屏',
            }.entries)
              ChoiceChip(
                label: Text(mode.value),
                selected: _suffix == mode.key,
                onSelected: (_) => setState(() => _suffix = mode.key),
              ),
          ],
        ),
        ReaderStyleColorRow(
          label: '正文颜色',
          raw:
              style.values['textColor$_suffix'] ??
              widget.value.effectiveTextColor.toARGB32(),
          onChanged: (color) => _update({'textColor$_suffix': color}),
        ),
        ReaderStyleColorRow(
          label: '强调颜色',
          raw:
              style.values['textAccentColor$_suffix'] ??
              widget.value.themePreset.accentColor.toARGB32(),
          onChanged: (color) => _update({'textAccentColor$_suffix': color}),
        ),
        ReaderStyleColorRow(
          label: '背景颜色',
          raw: style.integer('bgType$_suffix', -1) == 0
              ? style.values['bgStr$_suffix']
              : widget.value.themePreset.backgroundColor.toARGB32(),
          onChanged: (color) => _update({
            'bgType$_suffix': 0,
            'bgStr$_suffix': color is String
                ? color
                : '#${(color as int).toRadixString(16).padLeft(8, '0')}',
          }, clearUseCustomImage: true),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: ReaderTextureGallery(
            value: widget.value,
            onChanged: widget.onChanged,
            modeSuffix: _suffix,
            disabled: widget.backgroundLocked || isEinkSlot,
            autoSwitchPreset: false,
          ),
        ),
        ListTile(
          title: const Text('背景图片'),
          subtitle: Text(bgSubtitle),
          trailing: TextButton(
            onPressed: isEinkSlot || widget.backgroundLocked
                ? null
                : () => _update({
                    'bgType$_suffix': 0,
                    'bgStr$_suffix':
                        '#${widget.value.themePreset.backgroundColor.toARGB32().toRadixString(16)}',
                  }, clearUseCustomImage: true),
            child: const Text('移除'),
          ),
          onTap:
              widget.onPickImage == null ||
                  isEinkSlot ||
                  widget.backgroundLocked
              ? null
              : () async {
                  final image = await widget.onPickImage!();
                  if (image != null && mounted) {
                    _update({
                      'bgType$_suffix': 2,
                      'bgStr$_suffix': image.path,
                    }, clearUseCustomImage: true);
                  }
                },
        ),
        ReaderNumericControl(
          label: '背景图片不透明度',
          value: style.number('bgAlpha', 100),
          min: 0,
          max: 100,
          step: 1,
          format: (n) => '${n.round()}%',
          onChanged: (n) => _update({'bgAlpha': n.round()}),
        ),
      ],
    );
  }
}
