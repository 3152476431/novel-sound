import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fqapp/models/legado_book_source.dart';
import 'package:fqapp/models/media_item.dart';
import 'package:fqapp/pages/detail_page.dart';
import 'package:fqapp/pages/home_page.dart';
import 'package:fqapp/pages/home_provider.dart';
import 'package:fqapp/pages/plugin_novel_pages.dart';
import 'package:fqapp/pages/plugin_source_pages.dart';
import 'package:fqapp/services/legado_source_store.dart';
import 'package:fqapp/services/plugin_manager.dart';
import 'package:fqapp/widgets/book_source_switcher.dart';
import 'package:fqapp/widgets/plugin_source_unavailable_view.dart';

class _SpyHomeNotifier extends HomeNotifier {
  int loadCalls = 0;

  @override
  Future<void> load({bool manualRefresh = false}) async {
    loadCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  PluginInspection fakeInspect(String zipPath) {
    final text = File(zipPath).readAsStringSync();
    if (text.contains('v1.2.2')) {
      return const PluginInspection(
        id: 'org.fqapp.novel_official',
        name: '官方全媒体书源',
        version: '1.2.2',
        author: 'fqapp',
        description: '旧版内置官方全媒体书源',
        apiVersion: '1.0',
        capabilities: [
          'home',
          'search',
          'categories',
          'rankings',
          'detail',
          'chapters',
          'content',
          'bookReviews',
          'audio',
          'drama',
          'motion_comic',
          'comic',
        ],
        httpHosts: [],
        signedRequestHosts: ['api5-normal-sinfonlineb.fqnovel.com'],
        storage: true,
        trustLevel: 'official',
        wasmSize: 2048,
        publisher: 'official:org.fqapp',
      );
    }
    if (zipPath.contains('short_drama_discover')) {
      return const PluginInspection(
        id: 'org.fqapp.short_drama_discover',
        name: '短剧题材发现',
        version: '1.1.0',
        author: 'fqapp',
        description: '内置官方短剧发现插件',
        apiVersion: '1.0',
        capabilities: ['discover', 'drama'],
        httpHosts: [],
        signedRequestHosts: ['api5-normal-sinfonlineb.fqnovel.com'],
        storage: true,
        trustLevel: 'official',
        wasmSize: 1024,
        publisher: 'official:org.fqapp',
      );
    }
    return const PluginInspection(
      id: 'org.fqapp.novel_official',
      name: '官方全媒体书源',
      version: '1.2.3',
      author: 'fqapp',
      description: '内置官方全媒体书源',
      apiVersion: '1.0',
      capabilities: [
        'home',
        'search',
        'categories',
        'rankings',
        'detail',
        'chapters',
        'content',
        'bookReviews',
        'audio',
        'drama',
        'motion_comic',
        'comic',
      ],
      httpHosts: [],
      signedRequestHosts: ['api5-normal-sinfonlineb.fqnovel.com'],
      storage: true,
      trustLevel: 'official',
      wasmSize: 2048,
      publisher: 'official:org.fqapp',
    );
  }

  void wireBundledMocks(PluginManager mgr) {
    mgr.sourceSeparationOverride = true;
    mgr.allowBuiltInInstallInTest = true;
    mgr.documentsDirOverride = () async => tempDir;
    mgr.assetBytesLoaderOverride = (assetPath) async =>
        Uint8List.fromList('bundled:$assetPath:v1.2.3'.codeUnits);
    mgr.inspectZipOverride = fakeInspect;
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fq_source_sep_');
    SharedPreferences.setMockInitialValues({});
    PluginManager.instance.resetForTest();
    LegadoSourceStore.instance.resetForTest();
  });

  tearDown(() async {
    PluginManager.instance.resetForTest();
    LegadoSourceStore.instance.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'strict separation defaults activeSourceId==null to official plugin, detects disabled/missing/corrupted, and recovers cleanly',
    () async {
      final mgr = PluginManager.instance;
      wireBundledMocks(mgr);
      await mgr.init();

      // Seamless upgrade: activeSourceId is null, yet effectiveActivePlugin is
      // automatically the built-in official full-media plugin.
      expect(mgr.activeSourceId, isNull);
      expect(mgr.defaultOfficialPluginStatus, DefaultPluginStatus.ready);
      expect(
        mgr.effectiveActivePlugin?.id,
        PluginManager.defaultOfficialPluginId,
      );
      expect(
        mgr.resolvePluginForItemSource('fanqie')?.id,
        PluginManager.defaultOfficialPluginId,
      );

      // 1. Disabling official plugin blocks fallback (effectiveActivePlugin == null).
      await mgr.setEnabled(PluginManager.defaultOfficialPluginId, false);
      expect(mgr.defaultOfficialPluginStatus, DefaultPluginStatus.disabled);
      expect(mgr.effectiveActivePlugin, isNull);
      expect(mgr.resolvePluginForItemSource('fanqie'), isNull);

      // One-tap recovery re-enables official plugin.
      final reEnabled = await mgr.recoverDefaultOfficialPlugin();
      expect(reEnabled?.id, PluginManager.defaultOfficialPluginId);
      expect(mgr.defaultOfficialPluginStatus, DefaultPluginStatus.ready);
      expect(
        mgr.effectiveActivePlugin?.id,
        PluginManager.defaultOfficialPluginId,
      );

      // 2. Corrupting official plugin on disk (deleted ZIP) marks corrupted
      //    and blocks fallback until explicit recovery restores bundled asset.
      final zipFile = File(mgr.effectiveActivePlugin!.zipPath);
      await zipFile.delete();
      expect(mgr.defaultOfficialPluginStatus, DefaultPluginStatus.corrupted);
      expect(mgr.effectiveActivePlugin, isNull);

      final repaired = await mgr.recoverDefaultOfficialPlugin();
      expect(repaired?.id, PluginManager.defaultOfficialPluginId);
      expect(await zipFile.exists(), isTrue);
      expect(mgr.defaultOfficialPluginStatus, DefaultPluginStatus.ready);

      // 3. Uninstalling official plugin marks missing and blocks fallback.
      await mgr.uninstall(PluginManager.defaultOfficialPluginId);
      expect(mgr.defaultOfficialPluginStatus, DefaultPluginStatus.missing);
      expect(mgr.effectiveActivePlugin, isNull);

      final restored = await mgr.recoverDefaultOfficialPlugin();
      expect(restored?.id, PluginManager.defaultOfficialPluginId);
      expect(mgr.defaultOfficialPluginStatus, DefaultPluginStatus.ready);
    },
  );

  test(
    'bundled official plugin auto-upgrades older installed version while preserving enabled state',
    () async {
      final mgr = PluginManager.instance;
      wireBundledMocks(mgr);
      // Seed an older v1.2.2 copy on disk before restart.
      final oldZip = File(p.join(tempDir.path, 'old_v122.zip'));
      await oldZip.writeAsString('legacy:v1.2.2');
      await mgr.init();
      await mgr.installZip(oldZip.path);
      await mgr.setEnabled(PluginManager.defaultOfficialPluginId, false);
      expect(
        mgr.findById(PluginManager.defaultOfficialPluginId)?.version,
        '1.2.2',
      );

      // Simulate restart with newer v1.2.3 bundled in APK.
      mgr.resetForTest();
      wireBundledMocks(mgr);
      await mgr.init();
      final upgraded = mgr.findById(PluginManager.defaultOfficialPluginId);
      expect(upgraded?.version, '1.2.3');
      // User's disabled toggle must be preserved across auto-upgrade.
      expect(upgraded?.enabled, isFalse);
    },
  );

  testWidgets(
    'HomePage and PluginDramaTabPage never hit legacy direct HomeNotifier when official plugin is disabled, and one-tap recovery restores access',
    (tester) async {
      final mgr = PluginManager.instance;
      wireBundledMocks(mgr);
      await tester.runAsync(() async {
        await mgr.init();
        await mgr.setEnabled(PluginManager.defaultOfficialPluginId, false);
      });

      final spyHome = _SpyHomeNotifier();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [homeProvider.overrideWith(() => spyHome)],
          child: const MaterialApp(home: HomePage()),
        ),
      );
      await tester.pumpAndSettle();

      // Strict separation: legacy direct HomeNotifier must NOT be called!
      expect(spyHome.loadCalls, 0);
      expect(find.byType(PluginSourceUnavailableView), findsOneWidget);
      expect(find.text('默认官方书源插件已禁用'), findsOneWidget);
      expect(find.text('一键启用官方书源插件'), findsOneWidget);
      expect(find.text('书源未就绪'), findsOneWidget);

      // Also verify BookSourceSwitcherSheet never offers direct built-in Fanqie.
      await tester.tap(find.byType(BookSourceSwitcherChip));
      await tester.pumpAndSettle();
      expect(find.text('内置默认（番茄）'), findsNothing);
      expect(find.text('官方全媒体书源（已禁用）'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Verify Drama bottom tab also shows unavailable guidance when disabled.
      await tester.pumpWidget(const MaterialApp(home: PluginDramaTabPage()));
      await tester.pumpAndSettle();
      expect(find.byType(PluginSourceUnavailableView), findsOneWidget);
      expect(find.text('默认官方书源插件已禁用'), findsOneWidget);

      // Tap one-tap enable -> official plugin immediately recovers.
      await tester.tap(find.text('一键启用官方书源插件'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(mgr.defaultOfficialPluginStatus, DefaultPluginStatus.ready);
      expect(
        mgr.effectiveActivePlugin?.id,
        PluginManager.defaultOfficialPluginId,
      );
    },
  );

  testWidgets(
    'corrupted official plugin shows explicit repair guidance and repairs on tap',
    (tester) async {
      final mgr = PluginManager.instance;
      wireBundledMocks(mgr);
      await tester.runAsync(() async {
        await mgr.init();
      });
      mgr.markCorruptedForTest(PluginManager.defaultOfficialPluginId);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PluginSourceUnavailableView(featureLabel: '书城首页'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('默认官方书源插件已损坏'), findsOneWidget);
      expect(find.text('修复并恢复默认官方插件'), findsOneWidget);

      await tester.tap(find.text('修复并恢复默认官方插件'));
      await tester.pump();
      for (
        var i = 0;
        i < 40 && mgr.defaultOfficialPluginStatus != DefaultPluginStatus.ready;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(mgr.defaultOfficialPluginStatus, DefaultPluginStatus.ready);
      expect(
        mgr.effectiveActivePlugin?.id,
        PluginManager.defaultOfficialPluginId,
      );
    },
  );

  testWidgets(
    'openBookDetail routes legacy shelf items through plugin chain or unavailable guidance without falling back to direct DetailPage',
    (tester) async {
      final mgr = PluginManager.instance;
      wireBundledMocks(mgr);
      await tester.runAsync(() async {
        await mgr.init();
        await mgr.setEnabled(PluginManager.defaultOfficialPluginId, false);
      });

      final legacyBook = MediaItem(
        id: '7123456',
        title: '旧书架测试小说',
        cover: '',
        author: '旧作者',
        badge: '玄幻',
        ep: '第10章',
        kind: 'book',
        source: 'fanqie',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => openBookDetail(ctx, legacyBook),
                child: const Text('OpenBook'),
              ),
            ),
          ),
        ),
      );

      // While official plugin is disabled -> must open PluginSourceUnavailableView,
      // NOT direct DetailPage.
      await tester.tap(find.text('OpenBook'));
      await tester.pumpAndSettle();
      expect(find.byType(PluginSourceUnavailableView), findsOneWidget);
      expect(find.byType(DetailPage), findsNothing);

      // Re-enable official plugin -> routes to PluginNovelDetailPage (not DetailPage).
      await tester.tap(find.text('一键启用官方书源插件'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(PluginNovelDetailPage), findsOneWidget);
      expect(find.byType(DetailPage), findsNothing);
    },
  );

  testWidgets(
    'Legado book source stays usable side-by-side even when default official plugin is disabled',
    (tester) async {
      final mgr = PluginManager.instance;
      wireBundledMocks(mgr);
      final legado = LegadoSourceStore.instance;
      await tester.runAsync(() async {
        await mgr.init();
        await mgr.setEnabled(PluginManager.defaultOfficialPluginId, false);
        await legado.init();
        await legado.upsertAll(const [
          LegadoBookSource(
            bookSourceUrl: 'https://legado.test',
            bookSourceName: 'Legado测试源',
            enabled: true,
          ),
        ]);
        await legado.setActiveSource('https://legado.test');
      });

      final spyHome = _SpyHomeNotifier();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [homeProvider.overrideWith(() => spyHome)],
          child: const MaterialApp(home: HomePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(spyHome.loadCalls, 0);
      expect(find.byType(PluginSourceUnavailableView), findsNothing);
      expect(find.textContaining('Legado测试源'), findsWidgets);
    },
  );
}
