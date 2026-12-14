import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fqapp/l10n/app_localizations.dart';
import 'package:fqapp/services/app_locale_service.dart';
import 'package:fqapp/services/chinese_render_binding.dart';
import 'package:fqapp/services/reader_config_values.dart';
import 'package:fqapp/services/reader_content_config.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppLocaleService.instance.resetForTest();
    ReaderChineseConverter.resetForTest();
    ReaderChineseConverter.loadTableForTest(
      2,
      '简=簡\n体=體\n设=設\n置=置\n语=語\n言=言\n外观=外觀\n阅读=閱讀\n书架=書架\n界面=介面',
    );
    ReaderChineseConverter.loadTableForTest(
      1,
      '簡=简\n體=体\n設=设\n語=语\n外觀=外观\n閱讀=阅读\n書架=书架\n介面=界面',
    );
    ReaderContentConfig.global = const ReaderConfigValues();
  });

  tearDown(() {
    AppLocaleService.instance.resetForTest();
    ReaderChineseConverter.resetForTest();
  });

  test('persists zh_TW preference and syncs reader chineseConverterType', () async {
    final service = AppLocaleService.instance;
    expect(service.isTraditionalChinese, isFalse);

    await service.select(AppLocalePreference.zhTW);
    expect(service.isTraditionalChinese, isTrue);
    expect(service.materialLocale, AppLocalizations.traditionalChineseLocale);
    expect(ReaderContentConfig.global.integer('chineseConverterType'), 2);

    service.resetForTest();
    await service.load();
    expect(service.preference.value, AppLocalePreference.zhTW);

    await service.select(AppLocalePreference.zhCN);
    expect(service.isTraditionalChinese, isFalse);
    expect(ReaderContentConfig.global.integer('chineseConverterType'), 0);

    // Explicit T2S (1) chosen in reader must be preserved.
    await ReaderContentConfig.saveGlobal({'chineseConverterType': 1});
    await service.select(AppLocalePreference.zhTW);
    expect(ReaderContentConfig.global.integer('chineseConverterType'), 1);
  });

  test('convert and convertSpan preserve styles, recognizers, and ASCII', () async {
    final service = AppLocaleService.instance;
    await service.select(
      AppLocalePreference.zhTW,
      syncReaderConverter: false,
    );

    expect(service.convert('外观设置'), '外觀設置');
    expect(service.convert('ABC-123'), 'ABC-123');

    final recognizer = TapGestureRecognizer();
    addTearDown(recognizer.dispose);
    final original = TextSpan(
      text: '阅读',
      style: const TextStyle(fontSize: 16),
      recognizer: recognizer,
      children: const [
        TextSpan(text: '书架'),
        TextSpan(text: '123'),
      ],
    );

    final converted = service.convertSpan(original) as TextSpan;
    expect(converted.text, '閱讀');
    expect(converted.style?.fontSize, 16);
    expect(identical(converted.recognizer, recognizer), isTrue);
    expect((converted.children![0] as TextSpan).text, '書架');
    expect((converted.children![1] as TextSpan).text, '123');

    const asciiSpan = TextSpan(text: 'NO.001');
    expect(identical(service.convertSpan(asciiSpan), asciiSpan), isTrue);
  });

  test('matchesQuery supports searching in both Traditional and Simplified', () {
    final service = AppLocaleService.instance;
    expect(service.matchesQuery('外观设置', '外观'), isTrue);
    expect(service.matchesQuery('外观设置', '外觀'), isTrue);
    expect(service.matchesQuery('界面语言', '介面'), isTrue);
    expect(service.matchesQuery('界面语言', '音樂'), isFalse);
  });

  testWidgets(
    'TraditionalChineseRenderConverter converts and restores RenderParagraph',
    (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Text('外观设置'),
        ),
      );

      final renderParagraph = tester.renderObject<RenderParagraph>(
        find.byType(RichText),
      );
      expect(renderParagraph.text.toPlainText(), '外观设置');

      await AppLocaleService.instance.select(
        AppLocalePreference.zhTW,
        syncReaderConverter: false,
      );
      final converted = TraditionalChineseRenderConverter.instance
          .syncRenderTree(renderParagraph);
      expect(converted, isTrue);
      expect(renderParagraph.text.toPlainText(), '外觀設置');

      // Second pass on already-converted paragraph is a no-op.
      expect(
        TraditionalChineseRenderConverter.instance.syncRenderTree(
          renderParagraph,
        ),
        isFalse,
      );

      // Switching back to Simplified restores the original Simplified span.
      await AppLocaleService.instance.select(
        AppLocalePreference.zhCN,
        syncReaderConverter: false,
      );
      final restored = TraditionalChineseRenderConverter.instance
          .syncRenderTree(renderParagraph);
      expect(restored, isTrue);
      expect(renderParagraph.text.toPlainText(), '外观设置');
    },
  );
}
