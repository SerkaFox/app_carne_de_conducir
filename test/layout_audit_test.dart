// Layout audit: renders the main screens on narrow phones with large system
// font and fails if any word is broken mid-word across lines (e.g. "Провер/ь")
// or a RenderFlex overflows.
// Run: flutter test test/layout_audit_test.dart
import 'dart:io';

import 'package:autoescuela_tanya/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _word = RegExp(r'[\p{L}\p{N}]{2,}', unicode: true);

/// Words whose glyph boxes land on more than one line.
List<String> brokenWords(WidgetTester tester) {
  final out = <String>[];
  for (final element in find.byType(RichText).evaluate()) {
    final p = element.renderObject;
    if (p is! RenderParagraph || !p.hasSize || p.maxLines == 1) continue;
    final text = p.text.toPlainText(includeSemanticsLabels: false, includePlaceholders: true);
    for (final m in _word.allMatches(text)) {
      final boxes = p.getBoxesForSelection(TextSelection(baseOffset: m.start, extentOffset: m.end));
      if (boxes.isEmpty) continue;
      final tops = boxes.map((b) => b.top.round()).toSet();
      if (tops.length > 1) {
        out.add('"${m[0]}" in "${text.replaceAll('\n', ' ').substring(0, text.length.clamp(0, 70))}"');
      }
    }
  }
  return out;
}

Future<void> loadFonts() async {
  final loader = FontLoader('Manrope');
  for (final w in ['Medium', 'Bold', 'ExtraBold']) {
    loader.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Manrope-$w.ttf').readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  late StudyData data;

  setUpAll(() async {
    await loadFonts();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('app.tanya.autoescuela/translation'), (_) async => null);
    data = await loadStudyData();
  });

  final widths = [320.0, 360.0];
  final scales = [1.0, 1.15, 1.3]; // the app caps system scale at maxTextScale (1.3)
  final report = <String>[];
  final overflows = <String>[];

  Future<void> audit(WidgetTester tester, String name, Widget Function() page, {String lang = 'ru'}) async {
    for (final w in widths) {
      for (final s in scales) {
        appLang.value = lang;
        tester.view.physicalSize = Size(w * 3, 9000 * 3);
        tester.view.devicePixelRatio = 3;
        final errors = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (d) {
          final msg = d.exceptionAsString();
          if (msg.contains('overflowed')) {
            final loc = RegExp(r'(main|account)\.dart:\d+').firstMatch(d.toString())?.group(0) ?? '?';
            errors.add('${msg.split('\n').first} @$loc');
          }
        };
        await tester.pumpWidget(MaterialApp(
          theme: ThemeData(fontFamily: 'Manrope', useMaterial3: true),
          builder: clampTextScale,
          home: MediaQuery(
            data: MediaQueryData(size: Size(w, 9000), textScaler: TextScaler.linear(s)),
            child: Builder(builder: (_) => page()),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 1500));
        FlutterError.onError = old;
        final tag = '$name [$lang ${w.toInt()}dp x$s]';
        for (final b in brokenWords(tester).toSet()) {
          report.add('$tag $b');
        }
        for (final e in errors.toSet()) {
          overflows.add('$tag $e');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      }
    }
  }

  testWidgets('no mid-word breaks on narrow screens with large font', (tester) async {
    final progress = ProgressData();
    await tester.runAsync(() async {});
    for (final lang in ['ru', 'es']) {
      await audit(tester, 'Textbook', () => TextbookPage(data: data, progress: progress), lang: lang);
      for (final s in data.sections) {
        await audit(tester, 'Section ${s.id}', () => SectionLessonsPage(data: data, section: s, progress: progress), lang: lang);
      }
      for (final l in data.lessons) {
        await audit(tester, 'Lesson ${l.id}', () => LessonPage(data: data, lesson: l, progress: progress), lang: lang);
      }
      await audit(tester, 'Practice', () => PracticeHubPage(data: data, progress: progress), lang: lang);
      for (final exam in [true, false]) {
        await audit(tester, 'Exam exam=$exam',
            () => ExamPage(questions: data.examQuestions.take(30).toList(), progress: progress, isExam: exam, studyData: data),
            lang: lang);
      }
      for (final passed in [true, false]) {
        await audit(tester, 'Result passed=$passed',
            () => ResultPage(firstAttemptCorrect: 25, correctedAfterRetry: 3, total: 30, isExam: true, passed: passed),
            lang: lang);
      }
      await audit(tester, 'Guide', () => const GuidePage(), lang: lang);
      await audit(tester, 'Settings', () => SettingsPage(bridge: AppBridge()), lang: lang);
      await audit(tester, 'Glossary', () => GlossaryPage(terms: data.glossary), lang: lang);
      await audit(tester, 'Home', () => const HomePage(), lang: lang);
      await audit(tester, 'Login', () => LoginPage(onDone: () {}), lang: lang);
    }
    final out = File('build/layout_audit.txt')..createSync(recursive: true);
    out.writeAsStringSync([...report, '--- overflows', ...overflows].join('\n'));
    // ignore: avoid_print
    print('broken words: ${report.length}, overflows: ${overflows.length} -> build/layout_audit.txt');
    expect(report, isEmpty, reason: report.take(40).join('\n'));
    expect(overflows, isEmpty, reason: overflows.take(40).join('\n'));
  }, timeout: const Timeout(Duration(minutes: 30)));
}
