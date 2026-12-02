import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'nav_stub.dart' if (dart.library.js_interop) 'nav_web.dart';

part 'account.dart';
part 'usage.dart';

/// Current UI/content language: 'ru' or 'es'.
final appLang = ValueNotifier<String>('ru');
bool get isEs => appLang.value == 'es';
String tr(String ru, String es) => isEs ? es : ru;

/// Russian noun form for [n]: 1 вопрос, 2 вопроса, 5 вопросов (11–14 → many).
String ruPlural(int n, String one, String few, String many) {
  final m100 = n.abs() % 100, m10 = n.abs() % 10;
  if (m100 >= 11 && m100 <= 14) return many;
  if (m10 == 1) return one;
  if (m10 >= 2 && m10 <= 4) return few;
  return many;
}

/// Largest system font scale the layout is designed for (Android "huge" ≈ 1.3);
/// bigger accessibility scales are capped so cards and buttons stay usable.
const maxTextScale = 1.3;

/// Caps the system text scale at [maxTextScale].
Widget clampTextScale(BuildContext context, Widget? child) {
  final mq = MediaQuery.of(context);
  return MediaQuery(
    data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: maxTextScale)),
    child: child ?? const SizedBox.shrink(),
  );
}

/// Current text scale factor (1.0 = default system font).
double textScaleOf(BuildContext context) => MediaQuery.textScalerOf(context).scale(100) / 100;

/// Text that never breaks a word in the middle: if its longest word is wider
/// than the available width (narrow phone, big system font), the font shrinks
/// just enough for that word to fit. Not for use under IntrinsicHeight/Width.
class WordSafeText extends StatelessWidget {
  const WordSafeText(this.data, {super.key, this.style, this.maxLines, this.overflow, this.textAlign, this.minScale = .6});
  final String data;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final double minScale;

  static final _space = RegExp(r'\s+');

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      var st = DefaultTextStyle.of(context).style.merge(style);
      if (c.hasBoundedWidth && c.maxWidth > 0) {
        final scaler = MediaQuery.textScalerOf(context);
        final dir = Directionality.of(context);
        var widest = 0.0;
        for (final w in data.split(_space)) {
          if (w.length < 6) continue;
          final tp = TextPainter(text: TextSpan(text: w, style: st), textScaler: scaler, textDirection: dir, maxLines: 1)..layout();
          if (tp.width > widest) widest = tp.width;
          tp.dispose();
        }
        if (widest > c.maxWidth && st.fontSize != null) {
          final k = (c.maxWidth / widest * .97).clamp(minScale, 1.0);
          st = st.copyWith(fontSize: st.fontSize! * k, letterSpacing: st.letterSpacing == null ? null : st.letterSpacing! * k);
        }
      }
      return Text(data, style: st, maxLines: maxLines, overflow: overflow, textAlign: textAlign);
    });
  }
}

/// Header height that grows with the system font and on narrow phones,
/// so multi-line hero titles are not clipped.
double heroHeight(BuildContext context, double base) {
  final narrow = MediaQuery.sizeOf(context).width < 400 ? 60.0 : 0.0;
  return base + narrow + (textScaleOf(context) - 1) * base * .6;
}

/// "N вопрос/вопроса/вопросов" / "N pregunta/preguntas".
String qCount(int n) => tr('$n\u00a0${ruPlural(n, 'вопрос', 'вопроса', 'вопросов')}', '$n\u00a0${n == 1 ? 'pregunta' : 'preguntas'}');

/// The original bank stores explanations in UPPER CASE; make them readable.
String sentenceCase(String text) {
  final t = text.trim();
  if (t.isEmpty || t != t.toUpperCase()) return t;
  final lower = t.toLowerCase();
  return lower.replaceAllMapped(
    RegExp(r'(^|[.!?]\s+)(\p{L})', unicode: true),
    (m) => '${m[1]}${m[2]!.toUpperCase()}',
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('lang');
  final deviceLang = PlatformDispatcher.instance.locale.languageCode;
  appLang.value =
      saved ?? (kIsWeb ? (deviceLang == 'ru' ? 'ru' : 'es') : 'ru');
  await Account.instance.load();
  clearUrlFragment();
  runApp(const AutoescuelaApp());
  Usage.track('app_open');
}

Future<void> setAppLang(String lang) async {
  appLang.value = lang;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('lang', lang);
  Account.instance.push({'lang': lang});
}

const _ink = Color(0xFF18312D);
const _green = Color(0xFF1D6B57);
const _mint = Color(0xFFE7F3EE);
const _cream = Color(0xFFF8F5ED);
const _amber = Color(0xFFF2B84B);
const _permitBQuestionCount = 2864 + 50; // current bank + RD 518/2026 questions

// Must match the `version:` line in pubspec.yaml — compared against GitHub release tags.
const _appVersion = '2.0.5';
const _updateRepo = 'SerkaFox/app_carne_de_conducir';
/// Stable link to the APK of the latest GitHub release (asset must be named Prava-de-Ispana.apk).
const _apkUrl = 'https://github.com/$_updateRepo/releases/latest/download/Prava-de-Ispana.apk';
/// The Android app is offered on the web, except on iPhone/iPad where an APK is useless.
bool get _offerAndroidApp => kIsWeb && defaultTargetPlatform != TargetPlatform.iOS;

class AutoescuelaApp extends StatelessWidget {
  const AutoescuelaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (context, lang, _) => MaterialApp(
      key: ValueKey(lang),
      debugShowCheckedModeBanner: false,
      title: kIsWeb ? 'Teórico DGT · permiso B' : 'Prava de Ispana',
      theme: ThemeData(
        fontFamily: 'Manrope',
        colorScheme: ColorScheme.fromSeed(seedColor: _green, surface: _cream),
        scaffoldBackgroundColor: _cream,
        appBarTheme: const AppBarTheme(
          backgroundColor: _cream,
          foregroundColor: _ink,
          elevation: 0,
        ),
        cardTheme: const CardThemeData(
          elevation: 0,
          color: Colors.white,
          margin: EdgeInsets.zero,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _green,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        useMaterial3: true,
      ),
      builder: clampTextScale,
      home: const RootGate(),
    ),
    );
  }
}

class Question {
  const Question({
    required this.id,
    required this.question,
    required this.answers,
    required this.correctIndex,
    required this.explanation,
    required this.image,
    this.teacherExplanationRu,
    this.whyOtherAnswersWrongRu = const [],
    this.reasoningStepsRu = const [],
    this.memoryTipRu,
    this.keyTermsEsRu = const [],
    this.needsLegalReview = false,
    this.reviewNoteRu,
    this.primaryLessonId,
    this.secondaryLessonIds = const [],
    this.status = 'current',
    this.effectiveFrom,
    this.questionRu,
    this.answersRu = const [],
    this.explanationRu,
    this.teacherExplanationEs,
    this.whyOtherAnswersWrongEs = const [],
    this.reasoningStepsEs = const [],
    this.memoryTipEs,
    this.reviewNoteEs,
  });

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    id: json['id'] as String,
    question: json['question'] as String,
    answers: (json['answers'] as List<dynamic>).cast<String>(),
    correctIndex: json['correctIndex'] as int,
    explanation: json['explanation'] as String?,
    image: json['image'] as String?,
    questionRu: json['questionRu'] as String?,
    answersRu: (json['answersRu'] as List<dynamic>? ?? const []).cast<String>(),
    explanationRu: json['explanationRu'] as String?,
    teacherExplanationRu: json['teacherExplanationRu'] as String?,
    whyOtherAnswersWrongRu:
        (json['whyOtherAnswersWrongRu'] as List<dynamic>? ?? const [])
            .map((item) => AnswerReason.fromJson(item as Map<String, dynamic>))
            .toList(growable: false),
    reasoningStepsRu: (json['reasoningStepsRu'] as List<dynamic>? ?? const [])
        .cast<String>(),
    memoryTipRu: json['memoryTipRu'] as String?,
    keyTermsEsRu: (json['keyTermsEsRu'] as List<dynamic>? ?? const [])
        .map((item) => KeyTerm.fromJson(item as Map<String, dynamic>))
        .toList(growable: false),
    needsLegalReview: json['needsLegalReview'] as bool? ?? false,
    reviewNoteRu: json['reviewNoteRu'] as String?,
    primaryLessonId: json['primaryLessonId'] as String?,
    secondaryLessonIds:
        (json['secondaryLessonIds'] as List<dynamic>? ?? const [])
            .cast<String>(),
    status: json['status'] as String? ?? 'current',
    effectiveFrom: json['effectiveFrom'] as String?,
    teacherExplanationEs: json['teacherExplanationEs'] as String?,
    whyOtherAnswersWrongEs:
        (json['whyOtherAnswersWrongEs'] as List<dynamic>? ?? const [])
            .map((item) => AnswerReason.fromJson(item as Map<String, dynamic>))
            .toList(growable: false),
    reasoningStepsEs: (json['reasoningStepsEs'] as List<dynamic>? ?? const [])
        .cast<String>(),
    memoryTipEs: json['memoryTipEs'] as String?,
    reviewNoteEs: json['reviewNoteEs'] as String?,
  );

  final String id;
  final String question;
  final List<String> answers;
  final int correctIndex;
  final String? explanation;
  final String? image;
  final String? teacherExplanationRu;
  final List<AnswerReason> whyOtherAnswersWrongRu;
  final List<String> reasoningStepsRu;
  final String? memoryTipRu;
  final List<KeyTerm> keyTermsEsRu;
  final bool needsLegalReview;
  final String? reviewNoteRu;
  final String? primaryLessonId;
  final List<String> secondaryLessonIds;
  final String status;
  final String? effectiveFrom;
  final String? questionRu;
  final List<String> answersRu;
  final String? explanationRu;
  final String? teacherExplanationEs;
  final List<AnswerReason> whyOtherAnswersWrongEs;
  final List<String> reasoningStepsEs;
  final String? memoryTipEs;
  final String? reviewNoteEs;

  String? get teacherExplanation => isEs
      ? (teacherExplanationEs ??
            (explanation == null ? null : sentenceCase(explanation!)))
      : teacherExplanationRu;
  List<AnswerReason> get whyOtherAnswersWrong =>
      isEs ? whyOtherAnswersWrongEs : whyOtherAnswersWrongRu;
  List<String> get reasoningSteps => isEs ? reasoningStepsEs : reasoningStepsRu;
  String? get memoryTip => isEs ? memoryTipEs : memoryTipRu;
  String? get reviewNote => isEs ? reviewNoteEs : reviewNoteRu;
}

class AnswerReason {
  const AnswerReason({required this.label, required this.reason});
  factory AnswerReason.fromJson(Map<String, dynamic> json) => AnswerReason(
    label: json['label'] as String? ?? '',
    reason: json['reason'] as String? ?? '',
  );
  final String label;
  final String reason;
}

class KeyTerm {
  const KeyTerm({required this.es, required this.ru});
  factory KeyTerm.fromJson(Map<String, dynamic> json) =>
      KeyTerm(es: json['es'] as String? ?? '', ru: json['ru'] as String? ?? '');
  final String es;
  final String ru;
}

class QuestionProgress {
  QuestionProgress({
    this.sessions = 0,
    this.firstCorrect = 0,
    this.wrongAnswers = 0,
    this.retryCorrections = 0,
    int? box,
    this.everWrong = false,
    this.lastAt = 0,
  }) : box = box ?? 0;

  factory QuestionProgress.fromJson(Map<String, dynamic> json) {
    final fc = json['firstCorrect'] as int? ?? 0;
    final wr = json['wrongAnswers'] as int? ?? 0;
    return QuestionProgress(
      sessions: json['sessions'] as int? ?? 0,
      firstCorrect: fc,
      wrongAnswers: wr,
      retryCorrections: json['retryCorrections'] as int? ?? 0,
      // older data has no box: derive a conservative one
      box: json['box'] as int? ?? (wr == 0 && fc > 0 ? 1 : 0),
      everWrong: json['everWrong'] as bool? ?? wr > 0,
      lastAt: json['lastAt'] as int? ?? 0,
    );
  }

  int sessions;
  int firstCorrect;
  int wrongAnswers;
  int retryCorrections;

  /// Leitner box 0..5: 0 = failed last time, each correct answer on a later
  /// occasion moves it up one box. Immediate corrections don't count.
  int box;
  bool everWrong;
  int lastAt; // epoch seconds of the last first-answer

  static const _intervalsDays = [0, 1, 3, 7, 16, 35];

  double get difficulty => sessions == 0 ? 0 : wrongAnswers / sessions;

  void recordFirst(bool correct) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (correct) {
      // a second correct answer in the same hour proves little: only move up once per hour
      if (now - lastAt > 3600 || box == 0) box = (box + 1).clamp(0, 5);
    } else {
      box = 0;
      everWrong = true;
    }
    lastAt = now;
  }

  /// Due for a re-check (spaced repetition).
  bool get due {
    if (sessions == 0) return false;
    if (box == 0) return true;
    final age = DateTime.now().millisecondsSinceEpoch ~/ 1000 - lastAt;
    return age >= _intervalsDays[box] * 86400;
  }

  /// Probability of answering correctly now.
  double get knowChance {
    if (sessions == 0) return .45;
    const clean = [.40, .75, .90, .95, .97, .98];
    const shaky = [.35, .55, .78, .88, .94, .97];
    var p = (everWrong ? shaky : clean)[box];
    final ageDays = (DateTime.now().millisecondsSinceEpoch ~/ 1000 - lastAt) / 86400;
    if (lastAt > 0 && ageDays > 14) {
      // forgetting: drift towards 60% the longer it has not been practised
      final f = ((ageDays - 14) / 60).clamp(0.0, 1.0);
      p = p * (1 - f) + .6 * f;
    }
    return p;
  }

  Map<String, dynamic> toJson() => {
    'sessions': sessions,
    'firstCorrect': firstCorrect,
    'wrongAnswers': wrongAnswers,
    'retryCorrections': retryCorrections,
    'box': box,
    'everWrong': everWrong,
    'lastAt': lastAt,
  };
}

class DayStat {
  DayStat({this.seconds = 0, this.answered = 0, this.correct = 0});
  factory DayStat.fromJson(Map<String, dynamic> j) =>
      DayStat(seconds: j['s'] as int? ?? 0, answered: j['a'] as int? ?? 0, correct: j['c'] as int? ?? 0);
  int seconds, answered, correct;
  bool get active => answered > 0 || seconds >= 60;
  Map<String, dynamic> toJson() => {'s': seconds, 'a': answered, 'c': correct};
}

class ProgressData {
  ProgressData({
    this.examsCompleted = 0,
    this.examsPassed = 0,
    this.questionsPresented = 0,
    this.questionsFirstCorrect = 0,
    this.retryCorrections = 0,
    this.wrongAnswers = 0,
    this.studySeconds = 0,
    this.bestRun = 0,
    this.currentRun = 0,
    Map<String, QuestionProgress>? questions,
    Map<String, DayStat>? days,
  }) : questions = questions ?? {},
       days = days ?? {};

  factory ProgressData.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'] as Map<String, dynamic>? ?? {};
    return ProgressData(
      examsCompleted: json['examsCompleted'] as int? ?? 0,
      examsPassed: json['examsPassed'] as int? ?? 0,
      questionsPresented: json['questionsPresented'] as int? ?? 0,
      questionsFirstCorrect: json['questionsFirstCorrect'] as int? ?? 0,
      retryCorrections: json['retryCorrections'] as int? ?? 0,
      wrongAnswers: json['wrongAnswers'] as int? ?? 0,
      studySeconds: json['studySeconds'] as int? ?? 0,
      bestRun: json['bestRun'] as int? ?? 0,
      currentRun: json['currentRun'] as int? ?? 0,
      days: (json['days'] as Map<String, dynamic>? ?? {}).map(
        (k, v) => MapEntry(k, DayStat.fromJson(v as Map<String, dynamic>)),
      ),
      questions: rawQuestions.map(
        (id, value) => MapEntry(
          id,
          QuestionProgress.fromJson(value as Map<String, dynamic>),
        ),
      ),
    );
  }

  int examsCompleted;
  int examsPassed;
  int questionsPresented;
  int questionsFirstCorrect;
  int retryCorrections;
  int wrongAnswers;
  int studySeconds;
  int bestRun;
  int currentRun;
  final Map<String, QuestionProgress> questions;
  final Map<String, DayStat> days;

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  DayStat get today => days.putIfAbsent(dayKey(DateTime.now()), DayStat.new);

  void addStudyTime(int seconds) {
    if (seconds <= 0) return;
    studySeconds += seconds;
    today.seconds += seconds;
  }

  /// Consecutive days with activity, ending today or yesterday.
  int get streakDays {
    var d = DateTime.now();
    if (!(days[dayKey(d)]?.active ?? false)) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days[dayKey(d)]?.active ?? false) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// Questions answered correctly at least once and with no pending mistake.
  int get mastered => questions.values.where((q) => q.box >= 2).length;
  int get toConfirm => questions.values.where((q) => q.sessions > 0 && q.box < 2).length;

  bool get hasPredictionData => questionsPresented > 0;
  double get firstTryAccuracy =>
      questionsPresented == 0 ? 0 : questionsFirstCorrect / questionsPresented;

  double get passingChance {
    if (!hasPredictionData) return 0;
    final questionProbability =
        (questionsFirstCorrect + 15) / (questionsPresented + 20);
    var binomialPass = 0.0;
    for (var errors = 0; errors <= 3; errors++) {
      final correct = 30 - errors;
      binomialPass +=
          _combination(30, errors) *
          pow(1 - questionProbability, errors) *
          pow(questionProbability, correct);
    }
    if (examsCompleted == 0) return binomialPass.clamp(0.0, 1.0);
    final examRate = (examsPassed + 1) / (examsCompleted + 2);
    return (binomialPass * .7 + examRate * .3).clamp(0.0, 1.0);
  }

  /// [counts] = false: the answer was not given under exam conditions (lesson
  /// mini-test, question read in Russian, hint opened before answering). It is
  /// shown in the daily activity but does not touch the per-question history
  /// that drives the pass prediction, mastery and spaced repetition.
  void recordFirstAnswer(String id, bool correct, {bool counts = true}) {
    if (!counts) {
      today.answered++;
      if (correct) today.correct++;
      return;
    }
    final item = questions.putIfAbsent(id, QuestionProgress.new);
    item.sessions++;
    item.recordFirst(correct);
    questionsPresented++;
    today.answered++;
    if (correct) {
      today.correct++;
      currentRun++;
      if (currentRun > bestRun) bestRun = currentRun;
    } else {
      currentRun = 0;
    }
    if (correct) {
      item.firstCorrect++;
      questionsFirstCorrect++;
    } else {
      item.wrongAnswers++;
      wrongAnswers++;
    }
  }

  void recordRetryWrong(String id, {bool counts = true}) {
    if (!counts) return;
    questions.putIfAbsent(id, QuestionProgress.new).wrongAnswers++;
    wrongAnswers++;
  }

  void recordRetryCorrect(String id, {bool counts = true}) {
    if (!counts) return;
    questions.putIfAbsent(id, QuestionProgress.new).retryCorrections++;
    retryCorrections++;
  }

  void recordExam(bool passed) {
    examsCompleted++;
    if (passed) examsPassed++;
  }

  Map<String, dynamic> toJson() => {
    'examsCompleted': examsCompleted,
    'examsPassed': examsPassed,
    'questionsPresented': questionsPresented,
    'questionsFirstCorrect': questionsFirstCorrect,
    'retryCorrections': retryCorrections,
    'wrongAnswers': wrongAnswers,
    'studySeconds': studySeconds,
    'bestRun': bestRun,
    'currentRun': currentRun,
    'days': days.map((k, v) => MapEntry(k, v.toJson())),
    'questions': questions.map((id, value) => MapEntry(id, value.toJson())),
  };
}

int _combination(int n, int k) {
  var result = 1;
  for (var i = 1; i <= k; i++) {
    result = result * (n - k + i) ~/ i;
  }
  return result;
}

class AppBridge {
  static const _channel = MethodChannel('app.tanya.autoescuela/translation');

  Future<ProgressData> loadProgress() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('progress');
      if (raw == null || raw.isEmpty) return ProgressData();
      return ProgressData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    }
    try {
      final raw = await _channel.invokeMethod<String>('loadProgress');
      if (raw == null || raw.isEmpty) return ProgressData();
      return ProgressData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on PlatformException {
      return ProgressData();
    }
  }

  Future<void> saveProgress(ProgressData progress) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('progress', jsonEncode(progress.toJson()));
      Account.instance.push({'progress': progress.toJson()});
      return;
    }
    await _channel.invokeMethod<void>('saveProgress', {
      'json': jsonEncode(progress.toJson()),
    });
  }

  Future<String> translate(String text) async {
    return await _channel.invokeMethod<String>('translate', {'text': text}) ??
        text;
  }

  Future<String> loadStudentName() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('studentName') ?? '';
    }
    try {
      return await _channel.invokeMethod<String>('loadStudentName') ?? '';
    } on PlatformException {
      return '';
    }
  }

  Future<void> saveStudentName(String name) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('studentName', name);
      Account.instance.push({'name': name});
      return;
    }
    await _channel.invokeMethod<void>('saveStudentName', {'name': name});
  }

  Future<String> getDownloadPath() async {
    final path = await _channel.invokeMethod<String>('getDownloadPath');
    if (path == null) throw StateError('No download path available');
    return path;
  }

  Future<void> installApk(String path) async {
    await _channel.invokeMethod<void>('installApk', {'path': path});
  }
}

class UpdateInfo {
  const UpdateInfo({required this.version, required this.apkUrl});
  final String version;
  final String apkUrl;
}

class AppUpdater {
  const AppUpdater(this._bridge);
  final AppBridge _bridge;

  Future<UpdateInfo?> checkForUpdate() async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(
        Uri.parse(
          'https://api.github.com/repos/$_updateRepo/releases/latest',
        ),
      );
      request.headers.set('Accept', 'application/vnd.github+json');
      request.headers.set('User-Agent', 'TanyaEnCoche-App');
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode != 200) return null;
      final body = await response.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      var tag = (json['tag_name'] as String? ?? '').trim();
      if (tag.startsWith('v')) tag = tag.substring(1);
      final assets = (json['assets'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      final apkAssets = assets.where(
        (asset) =>
            (asset['name'] as String? ?? '').toLowerCase().endsWith('.apk'),
      );
      if (tag.isEmpty || apkAssets.isEmpty) return null;
      final apkUrl = apkAssets.first['browser_download_url'] as String?;
      if (apkUrl == null || !_isNewer(tag, _appVersion)) return null;
      return UpdateInfo(version: tag, apkUrl: apkUrl);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  bool _isNewer(String remote, String current) {
    List<int> parse(String value) =>
        value.split('.').map((part) => int.tryParse(part) ?? 0).toList();
    final remoteParts = parse(remote);
    final currentParts = parse(current);
    for (var i = 0; i < max(remoteParts.length, currentParts.length); i++) {
      final r = i < remoteParts.length ? remoteParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (r != c) return r > c;
    }
    return false;
  }

  Future<String> downloadApk(
    String url, {
    required void Function(double progress) onProgress,
  }) async {
    final dir = await _bridge.getDownloadPath();
    final file = File('$dir/update.apk');
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      final total = response.contentLength;
      var received = 0;
      final sink = file.openWrite();
      await for (final chunk in response) {
        received += chunk.length;
        sink.add(chunk);
        if (total > 0) onProgress(received / total);
      }
      await sink.close();
      return file.path;
    } finally {
      client.close(force: true);
    }
  }
}

class TextbookSection {
  const TextbookSection({
    required this.id,
    required this.titleRu,
    required this.titleEs,
    required this.descriptionRu,
    this.descriptionEs,
  });
  factory TextbookSection.fromJson(Map<String, dynamic> json) =>
      TextbookSection(
        id: json['sectionId'] as String,
        titleRu: json['titleRu'] as String,
        titleEs: json['titleEs'] as String,
        descriptionRu: json['descriptionRu'] as String,
        descriptionEs: json['descriptionEs'] as String?,
      );
  final String? descriptionEs;
  String get title => isEs ? titleEs : titleRu;
  String get description => isEs ? (descriptionEs ?? descriptionRu) : descriptionRu;
  final String id;
  final String titleRu;
  final String titleEs;
  final String descriptionRu;
}

class Lesson {
  const Lesson({
    required this.sectionId,
    required this.id,
    required this.titleRu,
    required this.titleEs,
    required this.theoryRu,
    required this.storyRu,
    required this.examTrapsRu,
    required this.memoryTipRu,
    required this.keyTermsEsRu,
    required this.sourceRefs,
    required this.diagram,
    required this.practiceQuestionIds,
    required this.sourceImageExamples,
    required this.status,
    required this.effectiveFrom,
    this.theoryEs = const [],
    this.storyEs = '',
    this.examTrapsEs = const [],
    this.memoryTipEs = '',
    this.reviewNoteRu,
    this.reviewNoteEs,
    this.ownPracticeQuestionIds = const [],
    this.factsEs = const [],
    this.factsRu = const [],
  });

  factory Lesson.fromJson(Map<String, dynamic> json) => Lesson(
    sectionId: json['sectionId'] as String,
    id: json['lessonId'] as String,
    titleRu: json['titleRu'] as String,
    titleEs: json['titleEs'] as String,
    theoryRu: (json['theoryRu'] as List<dynamic>? ?? const []).cast<String>(),
    storyRu: json['storyRu'] as String? ?? '',
    examTrapsRu: (json['examTrapsRu'] as List<dynamic>? ?? const [])
        .cast<String>(),
    memoryTipRu: json['memoryTipRu'] as String? ?? '',
    keyTermsEsRu: (json['keyTermsEsRu'] as List<dynamic>? ?? const [])
        .map((item) => KeyTerm.fromJson(item as Map<String, dynamic>))
        .toList(growable: false),
    sourceRefs: (json['sourceRefs'] as List<dynamic>? ?? const [])
        .cast<String>(),
    diagram: json['diagram'] as String?,
    practiceQuestionIds:
        (json['practiceQuestionIds'] as List<dynamic>? ?? const [])
            .cast<String>(),
    sourceImageExamples:
        (json['sourceImageExamples'] as List<dynamic>? ?? const [])
            .cast<String>(),
    status: json['status'] as String? ?? 'current',
    effectiveFrom: json['effectiveFrom'] as String?,
    theoryEs: (json['theoryEs'] as List<dynamic>? ?? const []).cast<String>(),
    storyEs: json['storyEs'] as String? ?? '',
    examTrapsEs: (json['examTrapsEs'] as List<dynamic>? ?? const [])
        .cast<String>(),
    memoryTipEs: json['memoryTipEs'] as String? ?? '',
    reviewNoteRu: json['reviewNoteRu'] as String?,
    reviewNoteEs: json['reviewNoteEs'] as String?,
    ownPracticeQuestionIds:
        (json['ownPracticeQuestionIds'] as List<dynamic>? ?? const []).cast<String>(),
    factsEs: (json['factsEs'] as List<dynamic>? ?? const []).cast<String>(),
    factsRu: (json['factsRu'] as List<dynamic>? ?? const []).cast<String>(),
  );
  final List<String> factsEs;
  final List<String> factsRu;
  List<String> get facts => isEs ? factsEs : (factsRu.isNotEmpty ? factsRu : factsEs);
  final List<String> ownPracticeQuestionIds;

  final List<String> theoryEs;
  final String storyEs;
  final List<String> examTrapsEs;
  final String memoryTipEs;
  String get title => isEs ? titleEs : titleRu;
  String get subtitle => isEs ? '' : titleEs;
  List<String> get theory => isEs && theoryEs.isNotEmpty ? theoryEs : theoryRu;
  String get story => isEs && storyEs.isNotEmpty ? storyEs : storyRu;
  List<String> get examTraps =>
      isEs && examTrapsEs.isNotEmpty ? examTrapsEs : examTrapsRu;
  String get memoryTip => isEs && memoryTipEs.isNotEmpty ? memoryTipEs : memoryTipRu;

  final String sectionId;
  final String id;
  final String titleRu;
  final String titleEs;
  final List<String> theoryRu;
  final String storyRu;
  final List<String> examTrapsRu;
  final String memoryTipRu;
  final List<KeyTerm> keyTermsEsRu;
  final List<String> sourceRefs;
  final String? diagram;
  final List<String> practiceQuestionIds;
  final List<String> sourceImageExamples;
  final String status;
  final String? effectiveFrom;
  /// A 'future' lesson becomes a normal one once its effective date has passed.
  bool get isFuture {
    if (status != 'future') return false;
    final from = DateTime.tryParse(effectiveFrom ?? '');
    return from == null || DateTime.now().isBefore(from);
  }
  final String? reviewNoteRu;
  final String? reviewNoteEs;
  String? get reviewNote => isEs ? reviewNoteEs : reviewNoteRu;
}

class SourceInfo {
  const SourceInfo({required this.key, required this.title, required this.url});
  factory SourceInfo.fromJson(Map<String, dynamic> json) => SourceInfo(
    key: json['key'] as String,
    title: json['title'] as String,
    url: json['url'] as String?,
  );
  final String key;
  final String title;
  final String? url;
}

class ModernSign {
  const ModernSign({
    required this.code,
    required this.nameEs,
    required this.meaningRu,
    this.meaningEs,
  });
  factory ModernSign.fromJson(Map<String, dynamic> json) => ModernSign(
    code: json['code'] as String,
    nameEs: json['nameEs'] as String,
    meaningRu: json['meaningRu'] as String,
    meaningEs: json['meaningEs'] as String?,
  );
  final String? meaningEs;
  String get meaning => isEs ? (meaningEs ?? meaningRu) : meaningRu;
  final String code;
  final String nameEs;
  final String meaningRu;
}

class StudyData {
  const StudyData({
    required this.currentQuestions,
    required this.futureQuestions,
    required this.sections,
    required this.lessons,
    required this.glossary,
    required this.sources,
    required this.modernSigns,
  });
  final List<Question> currentQuestions;
  final List<Question> futureQuestions;
  final List<TextbookSection> sections;
  final List<Lesson> lessons;
  final List<KeyTerm> glossary;
  final List<SourceInfo> sources;
  final List<ModernSign> modernSigns;

  Map<String, Question> get questionsById => {
    for (final question in [...currentQuestions, ...futureQuestions])
      question.id: question,
  };
  Map<String, Lesson> get lessonsById => {
    for (final lesson in lessons) lesson.id: lesson,
  };
  List<Question> get examQuestions {
    final activationDate = DateTime(2026, 10, 1);
    return DateTime.now().isBefore(activationDate)
        ? currentQuestions
        : [...currentQuestions, ...futureQuestions];
  }
}

Future<StudyData> loadStudyData() async {
  // Web uses our own rewritten bank; ?banco=antiguo shows the old one (testing only).
  final ownBank = !(kIsWeb && Uri.base.queryParameters['banco'] == 'antiguo');
  final raw = await Future.wait([
    rootBundle.loadString(
      ownBank
          ? 'assets/data/questions_b_own.json'
          : 'assets/data/questions_b_current.json',
    ),
    rootBundle.loadString('assets/data/questions_b_future.json'),
    rootBundle.loadString('assets/data/textbook_sections.json'),
    rootBundle.loadString('assets/data/textbook_lessons.json'),
    rootBundle.loadString('assets/data/textbook_glossary.json'),
    rootBundle.loadString('assets/data/textbook_sources.json'),
    rootBundle.loadString('assets/data/textbook_modern_signs.json'),
  ]);
  List<T> parseList<T>(
    String source,
    T Function(Map<String, dynamic>) fromJson,
  ) => (jsonDecode(source) as List<dynamic>)
      .map((item) => fromJson(item as Map<String, dynamic>))
      .toList(growable: false);
  final sourceDocument = jsonDecode(raw[5]) as Map<String, dynamic>;
  return StudyData(
    currentQuestions: parseList(raw[0], Question.fromJson),
    futureQuestions: ownBank ? const [] : parseList(raw[1], Question.fromJson),
    sections: parseList(raw[2], TextbookSection.fromJson),
    lessons: parseList(raw[3], Lesson.fromJson),
    glossary: parseList(raw[4], KeyTerm.fromJson),
    sources: (sourceDocument['sources'] as List<dynamic>)
        .map((item) => SourceInfo.fromJson(item as Map<String, dynamic>))
        .toList(growable: false),
    modernSigns: parseList(raw[6], ModernSign.fromJson),
  );
}

List<Question> adaptiveQuestionSelection(
  List<Question> all,
  ProgressData progress,
  int count, [
  Random? random,
]) {
  final generator = random ?? Random.secure();
  final pool = [...all];
  final result = <Question>[];
  // spaced repetition: questions due for a re-check weigh most, then new ones,
  // well-known ones rarely come back.
  double weight(Question q) {
    final item = progress.questions[q.id];
    if (item == null || item.sessions == 0) return 2.4;
    if (item.box == 0) return 9;
    if (item.due) return 6.0 - item.box;
    return .25 + (1 - item.knowChance) * 2;
  }
  while (result.length < count && pool.isNotEmpty) {
    final weights = pool.map(weight).toList(growable: false);
    final total = weights.fold<double>(0, (sum, w) => sum + w);
    var cursor = generator.nextDouble() * total;
    var chosen = 0;
    for (var index = 0; index < weights.length; index++) {
      cursor -= weights[index];
      if (cursor <= 0) {
        chosen = index;
        break;
      }
    }
    result.add(pool.removeAt(chosen));
  }
  return result;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

enum _UpdateStage { idle, checking, downloading, readyToInstall, error }

class _HomePageState extends State<HomePage> {
  final _bridge = AppBridge();
  late final _updater = AppUpdater(_bridge);
  late Future<ProgressData> _progress = _bridge.loadProgress();
  late Future<String> _studentName = _bridge.loadStudentName();
  StudyData? _studyData;
  bool _starting = false;
  _UpdateStage _updateStage = _UpdateStage.idle;
  double _updateProgress = 0;
  String? _updateVersion;
  String? _readyApkPath;

  @override
  void initState() {
    super.initState();
    _ensureStudyData().then((_) {
      if (mounted) setState(() {});
    });
    if (!kIsWeb) _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    setState(() => _updateStage = _UpdateStage.checking);
    final update = await _updater.checkForUpdate();
    if (!mounted) return;
    if (update == null) {
      setState(() => _updateStage = _UpdateStage.idle);
      return;
    }
    setState(() {
      _updateStage = _UpdateStage.downloading;
      _updateVersion = update.version;
      _updateProgress = 0;
    });
    try {
      final path = await _updater.downloadApk(
        update.apkUrl,
        onProgress: (value) {
          if (mounted) setState(() => _updateProgress = value);
        },
      );
      if (!mounted) return;
      setState(() {
        _updateStage = _UpdateStage.readyToInstall;
        _readyApkPath = path;
      });
      await _bridge.installApk(path);
    } catch (_) {
      if (mounted) setState(() => _updateStage = _UpdateStage.error);
    }
  }

  Future<void> _installUpdate() async {
    final path = _readyApkPath;
    if (path != null) await _bridge.installApk(path);
  }

  Future<void> _openSettings() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => SettingsPage(bridge: _bridge)));
    if (mounted) {
      setState(() {
        _studentName = _bridge.loadStudentName();
        _progress = _bridge.loadProgress();
      });
    }
  }

  Future<StudyData> _ensureStudyData() async =>
      _studyData ??= await loadStudyData();

  Future<void> _start({required bool exam}) async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final progress = await _progress;
      final studyData = await _ensureStudyData();
      final questions = studyData.examQuestions;
      final selected = adaptiveQuestionSelection(
        questions,
        progress,
        exam ? 30 : 15,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ExamPage(
            questions: selected,
            progress: progress,
            isExam: exam,
            studyData: studyData,
            usageMode: 'smart',
          ),
        ),
      );
      if (mounted) setState(() => _progress = _bridge.loadProgress());
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _openPractice() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final data = await _ensureStudyData();
      final progress = await _progress;
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PracticeHubPage(data: data, progress: progress)),
      );
      if (mounted) setState(() => _progress = _bridge.loadProgress());
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _openTextbook() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final data = await _ensureStudyData();
      final progress = await _progress;
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TextbookPage(data: data, progress: progress),
        ),
      );
      if (mounted) setState(() => _progress = _bridge.loadProgress());
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _cream,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: _amber, width: 2),
                boxShadow: [BoxShadow(color: _ink.withValues(alpha: .1), blurRadius: 8)],
              ),
              child: ClipOval(child: Image.asset('assets/tanyakoche_icon.png', fit: BoxFit.cover)),
            ),
            const SizedBox(width: 10),
            const Text('Teórico DGT', style: TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 18)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_rounded, color: _ink),
            tooltip: tr('Настройки', 'Ajustes'),
          ),
        ],
      ),
      body: Backdrop(child: SafeArea(
        child: FutureBuilder<ProgressData>(
          future: _progress,
          builder: (context, snapshot) {
            final progress = snapshot.data ?? ProgressData();
            return Center(child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                _UpdateBanner(
                  stage: _updateStage,
                  progress: _updateProgress,
                  version: _updateVersion,
                  onInstall: _installUpdate,
                ),
                FutureBuilder<String>(
                  future: _studentName,
                  builder: (context, nameSnapshot) {
                    final name = nameSnapshot.data;
                    final hasName = name != null && name.isNotEmpty;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: _amber, width: 2.5),
                            boxShadow: [BoxShadow(color: _ink.withValues(alpha: .12), blurRadius: 10, offset: const Offset(0, 4))],
                          ),
                          child: ClipOval(child: Image.asset('assets/tanyakoche_icon.png', fit: BoxFit.cover)),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            hasName
                                ? '$name en coche'
                                : tr('Ты за рулём', 'Tú al volante'),
                            style: const TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w900,
                              fontSize: 39,
                              letterSpacing: -1.2,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  'Tu camino al permiso B',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _green.withValues(alpha: .8),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: kIsWeb
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: Image.asset('assets/ui/hero_road.jpg', width: 560, height: 240, fit: BoxFit.cover),
                        )
                      : Image.asset('assets/tanyakoche_icon.png', width: 230, height: 230, fit: BoxFit.contain),
                ),
                const SizedBox(height: 16),
                JourneyPanel(progress: progress, data: _studyData),
                const SizedBox(height: 18),
                _HomeTile(
                  image: 'assets/ui/tb/cover.jpg',
                  colors: const [Color(0xFFF2B84B), Color(0xFFF7CF7A)],
                  dark: false,
                  kicker: tr('УЧЕБНИК', 'TEMARIO'),
                  title: tr('116 уроков', '116 lecciones'),
                  subtitle: tr('Правило, случай, мини-тест', 'Norma, caso real y minitest'),
                  onTap: _starting ? null : _openTextbook,
                ),
                const SizedBox(height: 12),
                _HomeTile(
                  image: 'assets/ui/hero_roundabout.jpg',
                  colors: const [Color(0xFF1D6B57), Color(0xFF2B8C71)],
                  kicker: tr('ПРАКТИКА', 'PRÁCTICA'),
                  title: tr('3 режима', '3 modos'),
                  subtitle: tr('Умная, по теме, мои ошибки', 'Inteligente, por tema, mis fallos'),
                  onTap: _starting ? null : _openPractice,
                ),
                const SizedBox(height: 12),
                _HomeTile(
                  image: 'assets/ui/hero_success.jpg',
                  colors: const [Color(0xFF0F2A24), Color(0xFF16483C)],
                  kicker: tr('ЭКЗАМЕН DGT', 'EXAMEN DGT'),
                  title: tr('30 вопросов · 30 минут', '30 preguntas · 30 min'),
                  subtitle: tr('Как настоящий: не больше 3 ошибок', 'Como el real: máximo 3 fallos'),
                  onTap: _starting ? null : () => _start(exam: true),
                ),
                if (_offerAndroidApp) ...[
                  const SizedBox(height: 12),
                  const _AndroidAppBanner(),
                ],
                if (_starting) ...[
                  const SizedBox(height: 14),
                  const Center(child: CircularProgressIndicator()),
                ],
                const SizedBox(height: 16),
                Text(
                  kIsWeb
                      ? tr('Permiso B · вопросы по правилам 2026 года · без рекламы',
                          'Permiso B · preguntas con las normas de 2026 · sin anuncios')
                      : tr('Permiso B · $_permitBQuestionCount актуальных вопросов · без рекламы',
                          'Permiso B · $_permitBQuestionCount preguntas actualizadas · sin anuncios'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _ink.withValues(alpha: .55)),
                ),
              ],
            )));
          },
        ),
      )),
    );
  }
}

class _PredictionCard extends StatelessWidget {
  const _PredictionCard({required this.progress});
  final ProgressData progress;

  @override
  Widget build(BuildContext context) {
    final percent = (progress.passingChance * 100).round();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _green,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Container(
            width: 70,
            height: 70,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .14),
              shape: BoxShape.circle,
            ),
            child: Text(
              progress.hasPredictionData ? '$percent%' : '—',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Прогноз сдачи', 'Probabilidad de aprobar'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  progress.hasPredictionData
                      ? tr('Оценка по ответам с первой попытки и истории экзаменов.',
                          'Estimación según tus aciertos al primer intento y tus exámenes.')
                      : tr('Пройди первую тренировку — появится персональная оценка.',
                          'Haz tu primera práctica y verás tu estimación personal.'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .78),
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
  });
  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(icon, color: _green, size: 22),
          const SizedBox(height: 7),
          Text(
            value,
            style: const TextStyle(
              color: _ink,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _ink.withValues(alpha: .58),
              fontSize: 11,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({
    required this.stage,
    required this.progress,
    required this.version,
    required this.onInstall,
  });
  final _UpdateStage stage;
  final double progress;
  final String? version;
  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    if (stage != _UpdateStage.downloading &&
        stage != _UpdateStage.readyToInstall) {
      return const SizedBox.shrink();
    }
    final isDownloading = stage == _UpdateStage.downloading;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _mint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            isDownloading
                ? Icons.download_rounded
                : Icons.system_update_rounded,
            color: _green,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isDownloading
                      ? 'Загрузка обновления $version…'
                      : 'Обновление $version готово к установке',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                if (isDownloading) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress > 0 ? progress : null,
                      minHeight: 5,
                      backgroundColor: Colors.white,
                      color: _green,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!isDownloading) ...[
            const SizedBox(width: 8),
            TextButton(onPressed: onInstall, child: const Text('Установить')),
          ],
        ],
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.bridge});
  final AppBridge bridge;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _controller = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.bridge.loadStudentName().then((name) {
      if (!mounted) return;
      setState(() {
        _controller.text = name;
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.bridge.saveStudentName(_controller.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr('Сохранено', 'Guardado'))));
  }

  Future<void> _confirmResetStatistics() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Сбросить статистику?', '¿Borrar estadísticas?')),
        content: Text(
          tr('Весь прогресс по вопросам, счётчики экзаменов и правильных ответов будут удалены безвозвратно.',
              'Se borrará para siempre todo tu progreso, los exámenes y los aciertos.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr('Отмена', 'Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('Сбросить', 'Borrar')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.bridge.saveProgress(ProgressData());
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr('Статистика сброшена', 'Estadísticas borradas'))));
  }

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      if (kIsWeb) _SettingsCard(icon: 'check', fallback: Icons.person_rounded, title: tr('Аккаунт', 'Cuenta'),
          child: _AccountBlock(onChanged: () => setState(() {}))),
      _SettingsCard(
        icon: 'book',
        fallback: Icons.help_rounded,
        title: tr('Как всё устроено', 'Cómo funciona todo'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('Подробное руководство: учебник, практика, экзамен, статистика и вероятность сдачи.',
              'Guía completa: temario, práctica, examen, estadísticas y probabilidad de aprobar.'),
              style: TextStyle(color: _ink.withValues(alpha: .65), height: 1.4)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GuidePage())),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            icon: const Icon(Icons.menu_book_rounded),
            label: Text(tr('Открыть руководство', 'Abrir la guía'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ]),
      ),
      _SettingsCard(
        icon: 'brain',
        fallback: Icons.translate_rounded,
        title: tr('Язык', 'Idioma'),
        child: SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'es', label: Text('🇪🇸  Español')),
            ButtonSegment(value: 'ru', label: Text('🇷🇺  Русский')),
          ],
          selected: {appLang.value},
          onSelectionChanged: (value) => setAppLang(value.first),
        ),
      ),
      _SettingsCard(
        icon: 'car',
        fallback: Icons.badge_rounded,
        title: tr('Твоё имя', 'Tu nombre'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('Появится на главной: «Имя en coche».', 'Aparecerá en el inicio: «Nombre en coche».'),
              style: TextStyle(color: _ink.withValues(alpha: .6))),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _controller,
                decoration: InputDecoration(
                  hintText: tr('Введите имя', 'Escribe tu nombre'),
                  filled: true,
                  fillColor: _cream,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => _save(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(height: 52, child: FilledButton(onPressed: _save, child: Text(tr('Сохранить', 'Guardar')))),
          ]),
        ]),
      ),
      if (_offerAndroidApp)
        _SettingsCard(
          icon: 'android',
          fallback: Icons.android_rounded,
          title: tr('Приложение для Android', 'App para Android'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
                tr('Всё то же самое, но работает без интернета и обновляется само. '
                    'После загрузки откройте файл и разрешите установку из браузера, если телефон спросит.',
                    'Lo mismo, pero funciona sin conexión y se actualiza sola. '
                    'Tras la descarga, abre el archivo y permite instalar desde el navegador si el móvil lo pide.'),
                style: TextStyle(color: _ink.withValues(alpha: .65), height: 1.4)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => launchSameTab(_apkUrl),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              icon: const Icon(Icons.download_rounded),
              label: Text(tr('Скачать APK', 'Descargar APK'), style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      _SettingsCard(
        icon: 'chart',
        fallback: Icons.bar_chart_rounded,
        title: tr('Статистика', 'Estadísticas'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('Обнулить прогресс, экзамены и вероятность сдачи. Аккаунт останется.',
              'Pon a cero tu progreso, exámenes y probabilidad de aprobar. La cuenta se mantiene.'),
              style: TextStyle(color: _ink.withValues(alpha: .6))),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _confirmResetStatistics,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFB83D32),
              side: const BorderSide(color: Color(0xFFB83D32)),
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.restart_alt_rounded),
            label: Text(tr('Сбросить статистику', 'Borrar estadísticas')),
          ),
        ]),
      ),
      Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(children: [
            Text('Teórico DGT · ${tr('версия', 'versión')} $_appVersion',
                style: TextStyle(color: _ink.withValues(alpha: .5), fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              tr('Изображения знаков: Wikimedia Commons (общественное достояние); R-402 — Majafego, CC BY-SA 4.0; R-400a/b/c, R-500 — Gigillo83, CC BY-SA 3.0.',
                  'Imágenes de señales: Wikimedia Commons (dominio público); R-402: Majafego, CC BY-SA 4.0; R-400a/b/c y R-500: Gigillo83, CC BY-SA 3.0.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: _ink.withValues(alpha: .45), fontSize: 11.5, height: 1.4),
            ),
          ]),
        ),
      ),
    ];
    return Scaffold(
      backgroundColor: _cream,
      body: Backdrop(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 190,
              backgroundColor: _night,
              foregroundColor: Colors.white,
              title: Text(tr('Настройки', 'Ajustes'), style: const TextStyle(fontWeight: FontWeight.w800)),
              actions: const [HomeAction()],
              flexibleSpace: FlexibleSpaceBar(
                background: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFF0F2A24), Color(0xFF16483C), Color(0xFF1D6B57)]),
                  ),
                  child: SafeArea(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 56, 22, 18),
                          child: Row(children: [
                            Container(
                              width: 64, height: 64,
                              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: _amber, width: 3)),
                              child: ClipOval(child: Image.asset('assets/tanyakoche_icon.png', fit: BoxFit.cover)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(tr('Всё под твой стиль учёбы', 'Todo a tu manera'),
                                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -.8)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: _loading
                      ? const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                          child: Column(children: [
                            for (var i = 0; i < items.length; i++)
                              Padding(padding: const EdgeInsets.only(bottom: 12), child: Stagger(index: i, child: items[i])),
                          ]),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Home-page call to action: download the Android app (web only).
class _AndroidAppBanner extends StatelessWidget {
  const _AndroidAppBanner();
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => launchSameTab(_apkUrl),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _green.withValues(alpha: .18)),
          ),
          child: LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth >= 420 * textScaleOf(context);
            final info = Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(color: _mint, shape: BoxShape.circle),
                child: const Icon(Icons.android_rounded, color: _green, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  WordSafeText(tr('Приложение для Android', 'App para Android'),
                      style: const TextStyle(color: _ink, fontSize: 16.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  WordSafeText(tr('Учись без интернета · бесплатно', 'Estudia sin conexión · gratis'),
                      style: TextStyle(color: _ink.withValues(alpha: .6), fontSize: 13.5)),
                ]),
              ),
            ]);
            final button = FilledButton.icon(
              onPressed: () => launchSameTab(_apkUrl),
              style: FilledButton.styleFrom(
                backgroundColor: _amber,
                foregroundColor: _ink,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.download_rounded, size: 20),
              label: Text(wide ? 'APK' : tr('Скачать APK', 'Descargar APK'), style: const TextStyle(fontWeight: FontWeight.w800)),
            );
            if (wide) return Row(children: [Expanded(child: info), const SizedBox(width: 8), button]);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [info, const SizedBox(height: 12), button]);
          }),
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.icon, required this.fallback, required this.title, required this.child});
  final String icon;
  final IconData fallback;
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: _ink.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          stat3d(icon, fallback, size: 40),
          const SizedBox(width: 10),
          Text(title, style: const TextStyle(color: _ink, fontSize: 19, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}

/// Fades and slides a child in, delayed by its position in a list.
class Stagger extends StatelessWidget {
  const Stagger({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + 70 * index.clamp(0, 12)),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) {
        // the first part of the duration acts as the stagger delay
        final start = (index.clamp(0, 12) * 70) / (420 + 70 * index.clamp(0, 12));
        final t = v <= start ? 0.0 : (v - start) / (1 - start);
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(0, 26 * (1 - t)), child: child),
        );
      },
      child: child,
    );
  }
}

String sectionArt(String sectionId) => 'assets/ui/tb/$sectionId.jpg';

class TextbookPage extends StatelessWidget {
  const TextbookPage({super.key, required this.data, required this.progress});
  final StudyData data;
  final ProgressData progress;

  int _lessonCount(String sectionId) =>
      data.lessons.where((l) => l.sectionId == sectionId).length;

  @override
  Widget build(BuildContext context) {
    Usage.track('textbook_open', '', true);
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1100 ? 3 : (width >= 640 ? 2 : 1);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Учебник permiso B', 'Temario permiso B')), actions: const [HomeAction()]),
      body: Backdrop(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                  sliver: SliverToBoxAdapter(child: Stagger(index: 0, child: _hero(context))),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  sliver: SliverToBoxAdapter(
                    child: Stagger(
                      index: 1,
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          if (!isEs)
                            _chip(context, Icons.translate_rounded, 'Словарь ES–RU',
                                () => GlossaryPage(terms: data.glossary)),
                          _chip(context, Icons.traffic_rounded, tr('Новые знаки 2025', 'Nuevas señales 2025'),
                              () => ModernSignsPage(signs: data.modernSigns)),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      mainAxisExtent: columns == 1 ? (width < 400 ? 152 : 132) + (textScaleOf(context) - 1) * 170 : 290,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => Stagger(
                        index: i + 2,
                        child: _SectionCard(
                          section: data.sections[i],
                          number: i + 1,
                          lessons: _lessonCount(data.sections[i].id),
                          compact: columns == 1,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => SectionLessonsPage(
                                data: data,
                                section: data.sections[i],
                                progress: progress,
                              ),
                            ),
                          ),
                        ),
                      ),
                      childCount: data.sections.length,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, IconData icon, String label, Widget Function() page) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: _green),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
      backgroundColor: Colors.white,
      side: const BorderSide(color: Color(0xFFDDE3DF)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page())),
    );
  }

  Widget _hero(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr('Учусь → закрепляю → сдаю', 'Aprendo → practico → apruebo'),
          style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -.8, height: 1.1),
        ),
        const SizedBox(height: 10),
        Text(
          tr('${data.lessons.length} коротких уроков: правило простыми словами, ситуация, ловушки экзамена и практика по каждой теме.',
              '${data.lessons.length} lecciones cortas: la norma en palabras sencillas, una situación real, las trampas del examen y práctica de cada tema.'),
          style: TextStyle(color: Colors.white.withValues(alpha: .88), height: 1.45, fontSize: 15),
        ),
      ],
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1D6B57), Color(0xFF2B8C71)]),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: _green.withValues(alpha: .25), blurRadius: 30, offset: const Offset(0, 14))],
      ),
      child: wide
          ? Row(
              children: [
                Expanded(child: Padding(padding: const EdgeInsets.all(30), child: text)),
                SizedBox(width: 340, height: 230, child: _FloatingArt(asset: 'assets/ui/tb/cover.jpg')),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 190, child: _FloatingArt(asset: 'assets/ui/tb/cover.jpg')),
                Padding(padding: const EdgeInsets.fromLTRB(22, 18, 22, 24), child: text),
              ],
            ),
    );
  }
}

/// An illustration that gently floats (slow vertical bob + zoom).
class _FloatingArt extends StatefulWidget {
  const _FloatingArt({required this.asset});
  final String asset;
  @override
  State<_FloatingArt> createState() => _FloatingArtState();
}

class _FloatingArtState extends State<_FloatingArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 5))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.translate(
          offset: Offset(0, -6 + 12 * t),
          child: Transform.scale(scale: 1.04 + .03 * t, child: child),
        );
      },
      child: Image.asset(widget.asset, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
    );
  }
}

class _SectionCard extends StatefulWidget {
  const _SectionCard({
    required this.section,
    required this.number,
    required this.lessons,
    required this.compact,
    required this.onTap,
  });
  final TextbookSection section;
  final int number;
  final int lessons;
  final bool compact;
  final VoidCallback onTap;
  @override
  State<_SectionCard> createState() => _SectionCardState();
}

class _SectionCardState extends State<_SectionCard> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final s = widget.section;
    final reform = s.id.startsWith('19_');
    final art = ClipRRect(
      borderRadius: BorderRadius.circular(widget.compact ? 18 : 0),
      child: AnimatedScale(
        scale: _hover ? 1.07 : 1,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        child: Image.asset(sectionArt(s.id), fit: BoxFit.cover, width: double.infinity, height: double.infinity),
      ),
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 2,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: reform ? const Color(0xFFFFF3D5) : _mint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                reform ? 'RD 518/2026' : '${tr('Раздел', 'Tema')} ${widget.number}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: reform ? const Color(0xFF9A6500) : _green,
                ),
              ),
            ),
            Text(
              tr('${widget.lessons} ${ruPlural(widget.lessons, 'урок', 'урока', 'уроков')}', '${widget.lessons} ${widget.lessons == 1 ? 'lección' : 'lecciones'}'),
              style: TextStyle(fontSize: 12, color: _ink.withValues(alpha: .5), fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 7),
        WordSafeText(
          s.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w800, height: 1.2),
        ),
        const SizedBox(height: 4),
        WordSafeText(
          s.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: _ink.withValues(alpha: .6), fontSize: 13, height: 1.3),
        ),
      ],
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        transform: Matrix4.translationValues(0, _hover ? -4 : 0, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: _ink.withValues(alpha: _hover ? .14 : .06),
              blurRadius: _hover ? 28 : 16,
              offset: Offset(0, _hover ? 14 : 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            child: widget.compact
                ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        SizedBox(width: MediaQuery.sizeOf(context).width < 400 ? 84 : 120, height: 108, child: art),
                        const SizedBox(width: 14),
                        Expanded(child: info),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: art),
                      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), child: info),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// A lesson counts as done when the questions of its mini-test were answered.
bool lessonDone(StudyData data, ProgressData progress, Lesson lesson) {
  final byId = data.questionsById;
  final ids = [...lesson.ownPracticeQuestionIds, ...lesson.practiceQuestionIds]
      .where(byId.containsKey)
      .take(4)
      .toList();
  if (ids.isEmpty) return false;
  return ids.every((id) => (progress.questions[id]?.sessions ?? 0) > 0);
}

const _night = Color(0xFF0F2A24);

class SectionLessonsPage extends StatefulWidget {
  const SectionLessonsPage({
    super.key,
    required this.data,
    required this.section,
    required this.progress,
  });
  final StudyData data;
  final TextbookSection section;
  final ProgressData progress;
  @override
  State<SectionLessonsPage> createState() => _SectionLessonsPageState();
}

class _SectionLessonsPageState extends State<SectionLessonsPage> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  final _stackKey = GlobalKey();
  final List<GlobalKey> _nodeKeys = [];
  Offset? _catPos;
  int _hop = 0;
  int? _catFrom; // where the kitten stood last time (persisted per section)
  bool _catLoaded = false;
  bool _travelled = false;

  String get _catKey => 'cat_${widget.section.id}';

  @override
  void initState() {
    super.initState();
    Usage.track('section_open', widget.section.id, true);
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      setState(() {
        _catFrom = prefs.getInt(_catKey);
        _catLoaded = true;
      });
    });
  }

  /// First show the kitten where it was last time, then drive it once to [target].
  void _syncCat(int target) {
    if (!_catLoaded) return;
    final from = _catFrom;
    if (!_travelled && from != null && from < target && from >= 0) {
      if (_catPos == null) {
        _placeCat(from);
        Future.delayed(const Duration(milliseconds: 1400), () {
          if (!mounted) return;
          _travelled = true;
          _placeCat(target);
          _saveCat(target);
        });
      }
      return;
    }
    _travelled = true;
    _placeCat(target);
    if (from != target) _saveCat(target);
  }

  Future<void> _saveCat(int index) async {
    _catFrom = index;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_catKey, index);
  }

  void _placeCat(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index < 0 || index >= _nodeKeys.length) return;
      final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
      final node = _nodeKeys[index].currentContext?.findRenderObject() as RenderBox?;
      if (stack == null || node == null) return;
      final c = node.localToGlobal(node.size.center(Offset.zero), ancestor: stack);
      if (_catPos == null || (c - _catPos!).distance > 2) {
        final travel = _catPos != null && (c - _catPos!).distance > 60;
        setState(() {
          if (travel) _hop++;
          _catPos = c;
        });
      }
      // cards slide in via Stagger: re-check once they settle
      Future.delayed(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        final n = _nodeKeys[index].currentContext?.findRenderObject() as RenderBox?;
        final st = _stackKey.currentContext?.findRenderObject() as RenderBox?;
        if (n == null || st == null) return;
        final c2 = n.localToGlobal(n.size.center(Offset.zero), ancestor: st);
        if (_catPos != null && (c2 - _catPos!).distance > 2 && (c2 - _catPos!).distance <= 60) {
          setState(() => _catPos = c2);
        }
      });
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _open(Lesson lesson) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPage(data: widget.data, lesson: lesson, progress: widget.progress),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final lessons = data.lessons.where((l) => l.sectionId == widget.section.id).toList(growable: false);
    final done = [for (final l in lessons) lessonDone(data, widget.progress, l)];
    final doneCount = done.where((d) => d).length;
    final current = done.indexWhere((d) => !d);
    final index = data.sections.indexWhere((s) => s.id == widget.section.id);
    while (_nodeKeys.length < lessons.length) {
      _nodeKeys.add(GlobalKey());
    }
    final catAt = current >= 0 ? current : lessons.length - 1;
    _syncCat(catAt);
    return Scaffold(
      backgroundColor: _cream,
      body: Backdrop(child: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: heroHeight(context, 330),
            backgroundColor: _night,
            foregroundColor: Colors.white,
            title: Text(widget.section.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            actions: const [HomeAction()],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: _SectionHero(
                section: widget.section,
                number: index + 1,
                total: lessons.length,
                done: doneCount,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 26, 18, 40),
                  child: Stack(
                    key: _stackKey,
                    clipBehavior: Clip.none,
                    children: [
                    Column(
                    children: [
                      for (var i = 0; i < lessons.length; i++)
                        Stagger(
                          index: i,
                          child: _RouteStop(
                            nodeKey: _nodeKeys[i],
                            lesson: lessons[i],
                            number: i + 1,
                            done: done[i],
                            current: i == current,
                            first: i == 0,
                            last: i == lessons.length - 1,
                            pulse: _pulse,
                            onTap: () => _open(lessons[i]),
                          ),
                        ),
                      const SizedBox(height: 18),
                      if (index >= 0 && index < data.sections.length - 1)
                        _NextSectionCard(
                          section: data.sections[index + 1],
                          onTap: () => Navigator.of(context).pushReplacement(
                            MaterialPageRoute<void>(
                              builder: (_) => SectionLessonsPage(
                                data: data,
                                section: data.sections[index + 1],
                                progress: widget.progress,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                    if (_catPos != null)
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 1300),
                        curve: Curves.easeInOutCubic,
                        left: _catPos!.dx - 30,
                        top: _catPos!.dy - 30,
                        child: IgnorePointer(child: _DrivingCat(pulse: _pulse, hop: _hop)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      )),
    );
  }
}

class _SectionHero extends StatelessWidget {
  const _SectionHero({required this.section, required this.number, required this.total, required this.done});
  final TextbookSection section;
  final int number, total, done;
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: .18)),
          ),
          child: Text(
            '${tr('РАЗДЕЛ', 'TEMA')} $number',
            style: const TextStyle(color: Color(0xFF9BE3C4), fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1.6),
          ),
        ),
        const SizedBox(height: 12),
        WordSafeText(
          section.title,
          style: TextStyle(color: Colors.white, fontSize: wide ? 40 : 30, fontWeight: FontWeight.w800, height: 1.05, letterSpacing: -1),
        ),
        const SizedBox(height: 10),
        Text(
          section.description,
          maxLines: 3,
          style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 15, height: 1.45),
        ),
        const SizedBox(height: 16),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            _ProgressRing(value: total == 0 ? 0 : done / total),
            Text(
              tr('Пройдено $done из $total', '$done de $total completadas'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
            ),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.schedule_rounded, size: 16, color: Colors.white.withValues(alpha: .6)),
              const SizedBox(width: 4),
              Text('≈ ${total * 3} min', style: TextStyle(color: Colors.white.withValues(alpha: .6), fontWeight: FontWeight.w700)),
            ]),
          ],
        ),
      ],
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F2A24), Color(0xFF16483C), Color(0xFF1D6B57)],
        ),
      ),
      child: Stack(
        children: [
          // soft glow blobs
          Positioned(right: -60, top: -40, child: _glow(260, const Color(0xFF3FD39A))),
          Positioned(left: -80, bottom: -90, child: _glow(240, const Color(0xFFF2B84B))),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 60, 22, 22),
                  child: wide
                      ? Row(
                          children: [
                            Expanded(child: text),
                            const SizedBox(width: 24),
                            SizedBox(
                              width: 330,
                              height: 230,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(28),
                                child: _FloatingArt(asset: sectionArt(section.id)),
                              ),
                            ),
                          ],
                        )
                      : Align(alignment: Alignment.bottomLeft, child: text),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glow(double size, Color c) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [c.withValues(alpha: .35), c.withValues(alpha: 0)]),
    ),
  );
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.value});
  final double value;
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => SizedBox.square(
        dimension: 34,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: v,
              strokeWidth: 4,
              backgroundColor: Colors.white.withValues(alpha: .15),
              color: const Color(0xFF3FD39A),
            ),
            Text('${(v * 100).round()}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

/// One lesson as a stop on a road: dashed lane line, node, card.
class _RouteStop extends StatelessWidget {
  const _RouteStop({
    required this.nodeKey,
    required this.lesson,
    required this.number,
    required this.done,
    required this.current,
    required this.first,
    required this.last,
    required this.pulse,
    required this.onTap,
  });
  final GlobalKey nodeKey;
  final Lesson lesson;
  final int number;
  final bool done, current, first, last;
  final Animation<double> pulse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final teaser = lesson.theory.isNotEmpty ? lesson.theory.first : '';
    // Road column is drawn behind (Positioned.fill height) instead of IntrinsicHeight,
    // so the card text can use LayoutBuilder-based WordSafeText.
    final narrow = MediaQuery.sizeOf(context).width < 400;
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 66),
          child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _HoverCard(
                highlight: current,
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${tr('Урок', 'Lección')} $number${current ? ' · ${tr('следующий', 'siguiente')}' : ''}',
                              style: TextStyle(
                                color: current ? const Color(0xFFB07A00) : _green,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            WordSafeText(lesson.title, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 17, height: 1.2)),
                            if (teaser.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              WordSafeText(
                                teaser,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: _ink.withValues(alpha: .6), fontSize: 13.5, height: 1.35),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (!narrow) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: current ? _ink : _mint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.arrow_forward_rounded, color: current ? Colors.white : _green, size: 20),
                      ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 56,
          child: Stack(
              alignment: Alignment.topCenter,
              children: [
                // the road
                Positioned(
                  top: first ? 28 : 0,
                  bottom: last ? null : 0,
                  height: last ? 28 : null,
                  child: Container(
                    width: 18,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B4744),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(first ? 9 : 0),
                        bottom: Radius.circular(last ? 9 : 0),
                      ),
                    ),
                    child: CustomPaint(painter: _DashPainter()),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: AnimatedBuilder(
                    animation: pulse,
                    builder: (_, _) => Container(
                      key: nodeKey,
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done ? const Color(0xFF2E9E6A) : (current ? _amber : Colors.white),
                        border: Border.all(color: done ? const Color(0xFF2E9E6A) : _ink.withValues(alpha: .15), width: 2),
                        boxShadow: [
                          if (current)
                            BoxShadow(
                              color: _amber.withValues(alpha: .25 + .35 * pulse.value),
                              blurRadius: 8 + 14 * pulse.value,
                              spreadRadius: 2 + 4 * pulse.value,
                            ),
                        ],
                      ),
                      child: done
                          ? const Icon(Icons.check_rounded, color: Colors.white, size: 22)
                          : (current
                                ? const SizedBox.shrink()
                                : Text('$number', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink))),
                    ),
                  ),
                ),
              ],
            ),
        ),
      ],
    );
  }
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: .85)
      ..strokeWidth = 2.5;
    for (double y = 4; y < size.height; y += 16) {
      canvas.drawLine(Offset(size.width / 2, y), Offset(size.width / 2, y + 8), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

/// Card that lifts on hover, with an optional amber glow outline.
class _HoverCard extends StatefulWidget {
  const _HoverCard({required this.child, required this.onTap, this.highlight = false});
  final Widget child;
  final VoidCallback onTap;
  final bool highlight;
  @override
  State<_HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<_HoverCard> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        transform: Matrix4.translationValues(_hover ? 4 : 0, 0, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: widget.highlight ? _amber : const Color(0xFFE6EAE7), width: widget.highlight ? 2 : 1),
          boxShadow: [
            BoxShadow(color: _ink.withValues(alpha: _hover ? .12 : .05), blurRadius: _hover ? 24 : 12, offset: const Offset(0, 6)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(color: Colors.transparent, child: InkWell(onTap: widget.onTap, child: widget.child)),
      ),
    );
  }
}

class _NextSectionCard extends StatelessWidget {
  const _NextSectionCard({required this.section, required this.onTap});
  final TextbookSection section;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: _night,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            SizedBox(width: MediaQuery.sizeOf(context).width < 420 ? 84 : 120, height: 96, child: Image.asset(sectionArt(section.id), fit: BoxFit.cover)),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('СЛЕДУЮЩАЯ ТЕМА', 'SIGUIENTE TEMA'),
                      style: const TextStyle(color: Color(0xFF9BE3C4), fontWeight: FontWeight.w800, fontSize: 11.5, letterSpacing: 1.4)),
                  const SizedBox(height: 4),
                  WordSafeText(section.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                ],
              ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Icon(Icons.arrow_forward_rounded, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}


class LessonPage extends StatelessWidget {
  const LessonPage({
    super.key,
    required this.data,
    required this.lesson,
    required this.progress,
  });
  final StudyData data;
  final Lesson lesson;
  final ProgressData progress;

  /// The lesson's own questions; if it has none, questions from the same section.
  List<Question> _lessonQuestions() {
    final byId = data.questionsById;
    final own = [...lesson.ownPracticeQuestionIds, ...lesson.practiceQuestionIds]
        .map((id) => byId[id])
        .whereType<Question>()
        .toList();
    if (own.isNotEmpty) return own;
    final ids = data.lessons.where((l) => l.sectionId == lesson.sectionId).map((l) => l.id).toSet();
    return data.examQuestions.where((q) => ids.contains(q.primaryLessonId)).toList();
  }

  List<Question> _quizQuestions() => _lessonQuestions().take(4).toList(growable: false);

  Future<void> _practice(BuildContext context) async {
    final all = _lessonQuestions();
    // after the 4 of the mini-test, prefer the rest of the lesson's questions
    final questions = (all.length > 4 ? all.skip(4).toList() : all).take(10).toList(growable: false);
    if (questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Для этого урока практика ещё готовится.',
              'La práctica de esta lección aún se está preparando.')),
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamPage(
          questions: questions,
          progress: progress,
          isExam: false,
          usageMode: 'lesson',
          studyData: data,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Usage.track('lesson_open', lesson.id, true);
    final sectionLessons = data.lessons.where((l) => l.sectionId == lesson.sectionId).toList();
    final pos = sectionLessons.indexWhere((l) => l.id == lesson.id) + 1;
    final section = data.sections.firstWhere((s) => s.id == lesson.sectionId);
    return StudyClock(progress: progress, child: Scaffold(
      backgroundColor: _cream,
      body: Backdrop(child: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: _LessonHero.heightFor(context, lesson, section, pos, sectionLessons.length),
            backgroundColor: _night,
            foregroundColor: Colors.white,
            title: Text(lesson.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            actions: const [HomeAction()],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: _LessonHero(lesson: lesson, section: section, pos: pos, total: sectionLessons.length),
            ),
          ),
          SliverToBoxAdapter(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _staggered([
          if (lesson.isFuture)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3D5),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                tr('Вступает ${lesson.effectiveFrom ?? '01.10.2026'}. Изучай заранее, но до этой даты правило не смешивается с обычным экзаменом.',
                    'En vigor desde ${lesson.effectiveFrom ?? '01.10.2026'}. Estúdialo con antelación; hasta esa fecha no entra en el examen.'),
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
            ),
          if (lesson.isFuture) const SizedBox(height: 12),
          if (lesson.reviewNote != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE8E4),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                lesson.reviewNote!,
                style: const TextStyle(color: _ink, fontWeight: FontWeight.w700, height: 1.35),
              ),
            ),
            const SizedBox(height: 12),
          ],
          _LessonArt(lessonId: lesson.id),
          const SizedBox(height: 18),
          _LessonBlock(
            title: tr('Правило', 'La norma'),
            children: lesson.theory,
            color: Colors.white,
          ),
          if (lesson.diagram != null && lesson.diagram!.endsWith('.jpg')) ...[
            const SizedBox(height: 12),
            _DiagramCard(asset: 'assets/textbook/diagrams/${lesson.diagram}'),
          ],
          if (lesson.facts.isNotEmpty) ...[
            const SizedBox(height: 12),
            _FactsCard(facts: lesson.facts),
          ],
          if (lesson.story.isNotEmpty) ...[
            const SizedBox(height: 12),
            _StoryCard(text: lesson.story),
          ],
          if (lesson.examTraps.isNotEmpty) ...[
            const SizedBox(height: 10),
            _LessonBlock(
              title: tr('Ловушка экзамена', 'Trampa del examen'),
              children: lesson.examTraps,
              color: const Color(0xFFFFE8E4),
            ),
          ],
          if (lesson.memoryTip.isNotEmpty) ...[
            const SizedBox(height: 12),
            _MemoryCard(text: lesson.memoryTip),
          ],
          if (!isEs && lesson.keyTermsEsRu.isNotEmpty) ...[
            const SizedBox(height: 10),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                child: ExpansionTile(
                  shape: const RoundedRectangleBorder(),
                  title: Text(tr('Испанские термины (${lesson.keyTermsEsRu.length})', 'Términos en español (${lesson.keyTermsEsRu.length})'),
                      style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 15)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final t in lesson.keyTermsEsRu)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('${t.es} — ${t.ru}', style: const TextStyle(color: _ink, height: 1.35)),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),
          _QuizCta(
            count: _lessonQuestions().length.clamp(0, 6),
            onTap: () => showLessonQuiz(context, data: data, lesson: lesson, progress: progress, pool: _lessonQuestions()),
          ),
          const SizedBox(height: 22),
          _LessonNav(data: data, lesson: lesson, progress: progress),
        ]),
      ),
      )))),
        ],
      )),

    ));
  }
}

List<Widget> _staggered(List<Widget> items) => [
  for (var i = 0; i < items.length; i++)
    items[i] is SizedBox ? items[i] : Stagger(index: i ~/ 2, child: items[i]),
];

class _LessonBlock extends StatelessWidget {
  const _LessonBlock({
    required this.title,
    required this.children,
    required this.color,
  });
  final String title;
  final List<String> children;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final trap = color == const Color(0xFFFFE8E4);
    final accent = trap ? const Color(0xFFD9534A) : _green;
    final icon = trap ? Icons.warning_amber_rounded : Icons.rule_rounded;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: _ink.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 5),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(color: accent.withValues(alpha: .1), borderRadius: BorderRadius.circular(8)),
                          child: Icon(icon, size: 16, color: accent),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          title.toUpperCase(),
                          style: TextStyle(color: accent, fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 1.2),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final item in children)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (children.length > 1)
                              Padding(
                                padding: const EdgeInsets.only(top: 1, right: 10),
                                child: Text(emojiFor(item), style: const TextStyle(fontSize: 17)),
                              ),
                            Expanded(
                              child: WordSafeText(item, style: const TextStyle(color: _ink, height: 1.5, fontSize: 15.5)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ),
          Positioned(left: 0, top: 0, bottom: 0, width: 5, child: ColoredBox(color: accent)),
        ],
      ),
    );
  }
}

class GlossaryPage extends StatefulWidget {
  const GlossaryPage({super.key, required this.terms});
  final List<KeyTerm> terms;

  @override
  State<GlossaryPage> createState() => _GlossaryPageState();
}

class _GlossaryPageState extends State<GlossaryPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final terms = query.isEmpty
        ? widget.terms
        : widget.terms
              .where(
                (term) =>
                    term.es.toLowerCase().contains(query) ||
                    term.ru.toLowerCase().contains(query),
              )
              .toList(growable: false);
    return Scaffold(
      appBar: AppBar(title: const Text('Словарь ES → RU')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Найти термин',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(17),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
              itemCount: terms.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, index) => ListTile(
                title: Text(
                  terms[index].es,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                subtitle: Text(terms[index].ru),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ModernSignsPage extends StatelessWidget {
  const ModernSignsPage({super.key, required this.signs});
  final List<ModernSign> signs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Новые знаки 2025', 'Nuevas señales 2025'))),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        itemCount: signs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 9),
        itemBuilder: (_, index) {
          final sign = signs[index];
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _mint,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    sign.code,
                    style: const TextStyle(
                      color: _green,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sign.nameEs,
                        style: const TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        sign.meaning,
                        style: const TextStyle(color: _ink, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class TranslationBlock {
  const TranslationBlock({
    required this.question,
    required this.answers,
    required this.explanation,
  });
  final String question;
  final List<String> answers;
  final String? explanation;
}

/// Status of one question in the bottom navigator.
enum _QStatus { unseen, answered, correct, wrong, corrected }

class ExamPage extends StatefulWidget {
  const ExamPage({
    super.key,
    required this.questions,
    required this.progress,
    required this.isExam,
    required this.studyData,
    this.usageMode = '',
  });
  final List<Question> questions;
  final ProgressData progress;
  final bool isExam;
  final StudyData studyData;
  /// Anonymous usage label for practice runs (smart / topic / mistakes / lesson).
  final String usageMode;

  @override
  State<ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<ExamPage> {
  final _bridge = AppBridge();

  /// Question currently on screen.
  int _index = 0;

  /// Training: the furthest question reached (the one still being worked on).
  int _frontier = 0;

  /// Answer chosen for each question (exam: may change until correction).
  late final List<int?> _chosen = List<int?>.filled(widget.questions.length, null);

  /// Training: per-question result once finished.
  late final List<_QStatus> _status =
      List<_QStatus>.filled(widget.questions.length, _QStatus.unseen);

  // Training state for the frontier question.
  int? _selected;
  bool _checked = false;
  bool _isRetry = false;
  int _firstAttemptCorrect = 0;
  int _correctedAfterRetry = 0;

  // Exam state.
  bool _corrected = false;

  TranslationBlock? _translation;

  /// Questions seen in Russian or with a hint/lesson before answering: on the
  /// real DGT exam there is neither, so they don't count for the pass prediction.
  final Set<int> _assisted = {};
  bool _assistNoteShown = false;

  bool _answeredAt(int i) =>
      widget.isExam ? _corrected : (i < _frontier || (i == _frontier && _checked));

  void _markAssisted(int i) {
    if (_answeredAt(i) || !_assisted.add(i) || _assistNoteShown) return;
    _assistNoteShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('С переводом или подсказкой вопрос не идёт в прогноз сдачи: на экзамене их не будет.',
            'Con traducción o ayuda, la pregunta no cuenta para la probabilidad de aprobar: en el examen no las tendrás.')),
      ));
    });
  }

  Question get _question => widget.questions[_index];
  bool get _reviewing => widget.isExam ? _corrected : _index < _frontier;

  TranslationBlock _buildTranslation(Question q) {
    final hasAnswersRu = q.answersRu.length == q.answers.length;
    final explanationEs = q.explanation?.trim();
    String? explanationRu;
    if (explanationEs?.isNotEmpty == true) {
      explanationRu = q.explanationRu?.trim().isNotEmpty == true
          ? q.explanationRu
          : (q.teacherExplanationRu?.trim().isNotEmpty == true
                ? q.teacherExplanationRu
                : explanationEs);
    }
    return TranslationBlock(
      question: q.questionRu?.trim().isNotEmpty == true ? q.questionRu! : q.question,
      answers: hasAnswersRu ? q.answersRu : q.answers,
      explanation: explanationRu,
    );
  }

  void _toggleTranslation() => setState(() {
    _translation = _translation == null ? _buildTranslation(_question) : null;
    if (_translation != null) _markAssisted(_index);
  });

  final _navScroll = ScrollController();

  // Exam clock: DGT permiso B gives 30 minutes for 30 questions.
  static const _examDuration = Duration(minutes: 30);
  Timer? _timer;
  Duration _left = _examDuration;

  @override
  void initState() {
    super.initState();
    Usage.track(widget.isExam ? 'exam_start' : 'practice_start', widget.isExam ? '' : widget.usageMode);
    if (widget.isExam) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _corrected) return;
        setState(() => _left -= const Duration(seconds: 1));
        if (_left <= Duration.zero) {
          _timer?.cancel();
          _correctExam(timeUp: true);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _navScroll.dispose();
    super.dispose();
  }

  Widget _clock() {
    final m = _left.inMinutes.remainder(60).toString().padLeft(2, '0');
    final sec = _left.inSeconds.remainder(60).toString().padLeft(2, '0');
    final low = _left.inMinutes < 5;
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: low ? const Color(0xFFFFE8E4) : _mint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 18, color: low ? const Color(0xFFB83D32) : _green),
          const SizedBox(width: 4),
          Text(
            '$m:$sec',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: low ? const Color(0xFFB83D32) : _ink,
            ),
          ),
        ],
      ),
    );
  }

  void _scrollNavTo(int index) {
    if (!_navScroll.hasClients) return;
    final target = (index * 40.0 - 120).clamp(0.0, _navScroll.position.maxScrollExtent);
    _navScroll.animateTo(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.questions.length) return;
    if (!widget.isExam && index > _frontier) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollNavTo(index));
    setState(() {
      _index = index;
      final keepRu = _translation != null;
      _translation = keepRu ? _buildTranslation(widget.questions[index]) : null;
      if (keepRu) _markAssisted(index);
    });
  }

  Future<void> _showTeacher({int? wrongAnswer}) async {
    _markAssisted(_index);
    final translated = _translation ?? (isEs ? null : _buildTranslation(_question));
    var openLesson = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cream,
      constraints: const BoxConstraints(maxWidth: 760),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => TeacherExplanationSheet(
        question: _question,
        translation: translated,
        wrongAnswer: wrongAnswer,
        onOpenLesson: _question.primaryLessonId == null
            ? null
            : () {
                openLesson = true;
                Navigator.pop(sheetContext);
              },
      ),
    );
    if (!mounted || !openLesson) return;
    final lesson = widget.studyData.lessonsById[_question.primaryLessonId];
    if (lesson != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LessonPage(
            data: widget.studyData,
            lesson: lesson,
            progress: widget.progress,
          ),
        ),
      );
    }
  }

  // ---------------- Training ----------------

  Future<void> _check() async {
    if (_selected == null || _checked) return;
    final selected = _selected!;
    final correct = selected == _question.correctIndex;
    setState(() {
      _checked = true;
      _chosen[_index] = selected;
      if (!_isRetry) {
        _status[_index] = correct ? _QStatus.correct : _QStatus.wrong;
        if (correct) _firstAttemptCorrect++;
      } else if (correct) {
        _status[_index] = _QStatus.corrected;
        _correctedAfterRetry++;
      }
    });
    final counts = !_assisted.contains(_index);
    if (_isRetry) {
      correct
          ? widget.progress.recordRetryCorrect(_question.id, counts: counts)
          : widget.progress.recordRetryWrong(_question.id, counts: counts);
    } else {
      widget.progress.recordFirstAnswer(_question.id, correct, counts: counts);
    }
    await _bridge.saveProgress(widget.progress);
    if (!correct && mounted) await _showTeacher(wrongAnswer: selected);
  }

  Future<void> _continueTraining() async {
    final correct = _selected == _question.correctIndex;
    if (!correct) {
      setState(() {
        _isRetry = true;
        _selected = null;
        _checked = false;
      });
      return;
    }
    if (_frontier < widget.questions.length - 1) {
      setState(() {
        _frontier++;
        _index = _frontier;
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollNavTo(_frontier));
        _selected = null;
        _checked = false;
        _isRetry = false;
        _translation = _translation == null ? null : _buildTranslation(_question);
        if (_translation != null) _markAssisted(_index);
      });
      return;
    }
    if (!mounted) return;
    Usage.track('practice_finish', widget.usageMode);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ResultPage(
          firstAttemptCorrect: _firstAttemptCorrect,
          correctedAfterRetry: _correctedAfterRetry,
          total: widget.questions.length,
          isExam: false,
          passed: true,
        ),
      ),
    );
  }

  // ---------------- Exam ----------------

  int get _examCorrect => [
    for (var i = 0; i < widget.questions.length; i++)
      if (_chosen[i] == widget.questions[i].correctIndex) i,
  ].length;

  Future<void> _correctExam({bool timeUp = false}) async {
    if (_corrected) return;
    final unanswered = _chosen.where((c) => c == null).length;
    final ok = timeUp ? true : await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Проверить экзамен?', '¿Corregir el examen?')),
        content: Text(
          unanswered == 0
              ? tr('После проверки ответы изменить нельзя.',
                  'Tras corregir ya no podrás cambiar las respuestas.')
              : tr('Без ответа: $unanswered. Они будут засчитаны как ошибки.',
                  'Sin responder: $unanswered. Contarán como fallos.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Вернуться', 'Volver')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Проверить', 'Corregir')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    for (var i = 0; i < widget.questions.length; i++) {
      final q = widget.questions[i];
      widget.progress.recordFirstAnswer(q.id, _chosen[i] == q.correctIndex, counts: !_assisted.contains(i));
    }
    final errors = widget.questions.length - _examCorrect;
    widget.progress.recordExam(errors <= 3);
    Usage.track('exam_finish', errors <= 3 ? 'pass' : 'fail');
    await _bridge.saveProgress(widget.progress);
    _timer?.cancel();
    if (!mounted) return;
    setState(() {
      _corrected = true;
      _index = 0;
      _translation = null;
    });
    if (timeUp) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Время вышло — экзамен проверен.', 'Se acabó el tiempo: examen corregido.'))),
      );
    }
  }

  _QStatus _statusOf(int i) {
    if (widget.isExam) {
      if (!_corrected) return _chosen[i] == null ? _QStatus.unseen : _QStatus.answered;
      return _chosen[i] == widget.questions[i].correctIndex ? _QStatus.correct : _QStatus.wrong;
    }
    return _status[i];
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    final total = widget.questions.length;
    final q = _question;
    final displayQuestion = _translation?.question ?? q.question;
    final displayAnswers = _translation?.answers ?? q.answers;
    final reviewing = _reviewing;
    final shownChoice = reviewing ? _chosen[_index] : (widget.isExam ? _chosen[_index] : _selected);
    final showResult = reviewing || (!widget.isExam && _checked);

    final image = q.image == null
        ? null
        : ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              'assets/${q.image}',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          );

    final questionBlock = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              displayQuestion,
              style: const TextStyle(
                color: _ink,
                fontSize: 21,
                fontWeight: FontWeight.w800,
                height: 1.25,
              ),
            ),
          ),
          ...[
            const SizedBox(width: 8),
            Material(
              color: _amber,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: tr('Учитель объяснит правило', 'El profesor explica la norma'),
                onPressed: () => _showTeacher(
                  wrongAnswer: showResult && shownChoice != null && shownChoice != q.correctIndex
                      ? shownChoice
                      : null,
                ),
                icon: const Icon(Icons.question_mark_rounded, color: _ink),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 16),
      for (var a = 0; a < displayAnswers.length; a++)
        AnswerTile(
          label: String.fromCharCode(65 + a),
          text: displayAnswers[a],
          selected: shownChoice == a,
          checked: showResult,
          correct: q.correctIndex == a,
          onTap: reviewing || (!widget.isExam && _checked)
              ? null
              : () => setState(() {
                  if (widget.isExam) {
                    _chosen[_index] = a;
                  } else {
                    _selected = a;
                  }
                }),
        ),
      if (!widget.isExam && _checked && !reviewing) _trainingFeedback(),
      if (widget.isExam && _corrected) _examFeedback(),
      const SizedBox(height: 12),
      _actionButtons(),
    ];

    return StudyClock(progress: widget.progress, child: Scaffold(
      appBar: AppBar(
        backgroundColor: _night,
        foregroundColor: Colors.white,
        title: Text(
          '${widget.isExam ? tr('Экзамен', 'Examen') : tr('Тренировка', 'Práctica')} · ${_index + 1}/$total',
        ),
        actions: [
          HomeAction(confirm: widget.isExam && !_corrected),
          if (widget.isExam && !_corrected) Center(child: _clock()),
          IconButton(
            tooltip: tr('Объяснить правило', 'Explicar la norma'),
            onPressed: () => _showTeacher(),
            icon: const Icon(Icons.help_rounded),
          ),
          if (q.primaryLessonId != null &&
              widget.studyData.lessonsById[q.primaryLessonId] != null)
            IconButton(
              tooltip: tr('Открыть урок', 'Abrir la lección'),
              onPressed: () {
                _markAssisted(_index);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => LessonPage(
                      data: widget.studyData,
                      lesson: widget.studyData.lessonsById[q.primaryLessonId]!,
                      progress: widget.progress,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.menu_book_rounded),
            ),
          if (!isEs)
            IconButton(
              tooltip: _translation == null ? 'Перевести' : 'Оригинал',
              onPressed: _toggleTranslation,
              icon: Icon(
                _translation == null ? Icons.translate_rounded : Icons.language_rounded,
              ),
            ),
        ],
      ),
      body: Backdrop(child: SafeArea(
        child: Column(
          children: [
            if (widget.isExam && _corrected) _examSummary(),
            if (!widget.isExam && _isRetry && !reviewing)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                color: const Color(0xFFFFF3D5),
                child: Text(
                  tr('Повтори правило и ответь ещё раз — этот вопрос нужно закрепить.',
                      'Repasa la norma y vuelve a responder: hay que afianzar esta pregunta.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
                ),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth >= 860;
                  if (wide) {
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (image != null)
                              Expanded(
                                flex: 5,
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(24, 20, 8, 20),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(maxHeight: box.maxHeight - 40),
                                      child: image,
                                    ),
                                  ),
                                ),
                              ),
                            Expanded(
                              flex: 6,
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(16, 20, 24, 24),
                                children: questionBlock,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        children: [
                          if (image != null) ...[
                            Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: MediaQuery.sizeOf(context).height * .32,
                                ),
                                child: image,
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          ...questionBlock,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            _navigator(),
          ],
        ),
      )),
    ));
  }

  Widget _trainingFeedback() {
    final correct = _selected == _question.correctIndex;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: correct ? const Color(0xFFE3F4EA) : const Color(0xFFFFE8E4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            correct ? Icons.check_circle_rounded : Icons.school_rounded,
            color: correct ? const Color(0xFF168455) : const Color(0xFFB83D32),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              correct
                  ? (_isRetry
                        ? tr('Теперь правильно — правило закреплено.', '¡Ahora sí! Norma afianzada.')
                        : tr('Верно с первой попытки!', '¡Correcto al primer intento!'))
                  : tr('Ответ неверный. Прочитай разбор учителя и попробуй снова.',
                      'Respuesta incorrecta. Lee la explicación del profesor y vuelve a intentarlo.'),
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _examFeedback() {
    final chosen = _chosen[_index];
    final correct = chosen == _question.correctIndex;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: correct ? const Color(0xFFE3F4EA) : const Color(0xFFFFE8E4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        correct
            ? tr('Верно.', 'Correcta.')
            : (chosen == null
                  ? tr('Без ответа — засчитано как ошибка.', 'Sin responder: cuenta como fallo.')
                  : tr('Ошибка. Нажми «?», чтобы увидеть разбор.', 'Fallo. Pulsa «?» para ver la explicación.')),
        style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _examSummary() {
    final total = widget.questions.length;
    final errors = total - _examCorrect;
    final passed = errors <= 3;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      color: passed ? const Color(0xFFE3F4EA) : const Color(0xFFFFE8E4),
      child: Text(
        passed
            ? tr('СДАН · ошибок: $errors из $total', 'APTO · fallos: $errors de $total')
            : tr('НЕ СДАН · ошибок: $errors из $total (допускается 3)',
                'NO APTO · fallos: $errors de $total (máximo 3)'),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: passed ? const Color(0xFF168455) : const Color(0xFFB83D32),
          fontWeight: FontWeight.w900,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _actionButtons() {
    final last = _index == widget.questions.length - 1;
    if (widget.isExam) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _index == 0 ? null : () => _goTo(_index - 1),
              icon: const Icon(Icons.chevron_left_rounded),
              label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Назад', 'Anterior'), maxLines: 1)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _corrected
                ? (last
                      ? FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Завершить', 'Finalizar'), maxLines: 1)),
                        )
                      : FilledButton.icon(
                          onPressed: () => _goTo(_index + 1),
                          icon: const Icon(Icons.chevron_right_rounded),
                          label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Далее', 'Siguiente'), maxLines: 1)),
                        ))
                : (last
                      ? FilledButton(
                          onPressed: () => _correctExam(),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Проверить', 'Corregir'), maxLines: 1)),
                        )
                      : FilledButton.icon(
                          onPressed: () => _goTo(_index + 1),
                          icon: const Icon(Icons.chevron_right_rounded),
                          label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Далее', 'Siguiente'), maxLines: 1)),
                        )),
          ),
        ],
      );
    }
    if (_reviewing) {
      return FilledButton.icon(
        onPressed: () => _goTo(_frontier),
        icon: const Icon(Icons.redo_rounded),
        label: Text(tr('Вернуться к текущему вопросу', 'Volver a la pregunta actual')),
      );
    }
    final correct = _selected == _question.correctIndex;
    return FilledButton(
      onPressed: _checked ? _continueTraining : (_selected == null ? null : _check),
      child: Text(
        !_checked
            ? tr('Проверить ответ', 'Comprobar')
            : (!correct
                  ? tr('Повторить этот вопрос', 'Repetir esta pregunta')
                  : (last
                        ? tr('Показать результат', 'Ver resultado')
                        : tr('Следующий вопрос', 'Siguiente pregunta'))),
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _navigator() {
    final total = widget.questions.length;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _ink.withValues(alpha: .08))),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (MediaQuery.sizeOf(context).width < 860)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              controller: _navScroll,
              child: Row(
                children: [
                  for (var i = 0; i < total; i++)
                    Padding(padding: const EdgeInsets.only(right: 6), child: _navCell(i)),
                ],
              ),
            )
          else
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < total; i++) _navCell(i),
                  ],
                ),
              ),
            ),
          if (widget.isExam && !_corrected) ...[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: FilledButton.icon(
                onPressed: () => _correctExam(),
                style: FilledButton.styleFrom(
                  backgroundColor: _amber,
                  foregroundColor: _ink,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                icon: const Icon(Icons.fact_check_rounded),
                label: Text(
                  tr('Проверить экзамен · отвечено ${_chosen.where((c) => c != null).length}/$total',
                      'Corregir examen · ${_chosen.where((c) => c != null).length}/$total respondidas'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _navCell(int i) {
    final status = _statusOf(i);
    final current = i == _index;
    final enabled = widget.isExam || i <= _frontier;
    Color bg;
    Color fg = _ink;
    switch (status) {
      case _QStatus.correct:
        bg = const Color(0xFF2E9E6A);
        fg = Colors.white;
      case _QStatus.wrong:
        bg = const Color(0xFFD9534A);
        fg = Colors.white;
      case _QStatus.corrected:
        bg = _amber;
      case _QStatus.answered:
        bg = _green.withValues(alpha: .85);
        fg = Colors.white;
      case _QStatus.unseen:
        bg = enabled ? _mint : const Color(0xFFF1F1EE);
        fg = enabled ? _ink : _ink.withValues(alpha: .35);
    }
    return InkWell(
      onTap: enabled ? () => _goTo(i) : null,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: current ? _ink : Colors.transparent,
            width: 2.2,
          ),
        ),
        child: Text(
          '${i + 1}',
          style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 13),
        ),
      ),
    );
  }
}


class TeacherExplanationSheet extends StatelessWidget {
  const TeacherExplanationSheet({
    super.key,
    required this.question,
    required this.translation,
    this.wrongAnswer,
    this.onOpenLesson,
  });
  final Question question;
  final TranslationBlock? translation;
  final int? wrongAnswer;
  final VoidCallback? onOpenLesson;

  @override
  Widget build(BuildContext context) {
    final answers = translation?.answers ?? question.answers;
    final correct = answers[question.correctIndex];
    final explanation =
        question.teacherExplanation ??
        translation?.explanation ??
        question.explanation?.trim();
    final editorial = editorialNoteFor(question);
    final wrongLabel = wrongAnswer == null
        ? null
        : String.fromCharCode(65 + wrongAnswer!);
    String? specificWrongReason;
    if (wrongLabel != null) {
      for (final item in question.whyOtherAnswersWrong) {
        if (item.label == wrongLabel) {
          specificWrongReason = item.reason;
          break;
        }
      }
    }
    final reasoning = question.reasoningSteps.isNotEmpty
        ? question.reasoningSteps
        : [
            tr('Прочитай вопрос до конца и выдели ключевое условие.',
                'Lee la pregunta entera y localiza la condición clave.'),
            tr('Определи применимое правило, а не ориентируйся на знакомые слова.',
                'Identifica la norma aplicable; no te fíes de palabras conocidas.'),
            tr('Сравни каждый вариант с условием и исключи противоречащие ему.',
                'Compara cada opción con la condición y descarta las que la contradicen.'),
          ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .82,
          ),
          child: ListView(
            children: [
              Center(
                child: Container(
                  width: 46,
                  height: 5,
                  decoration: BoxDecoration(
                    color: _ink.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Icon(Icons.school_rounded, color: _green, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr('Разбор преподавателя', 'Explicación del profesor'),
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _TeacherBlock(
                title: tr('Какой ответ правильный', 'Respuesta correcta'),
                body: correct,
                color: const Color(0xFFE3F4EA),
              ),
              if (wrongAnswer != null && wrongAnswer! < answers.length) ...[
                const SizedBox(height: 10),
                _TeacherBlock(
                  title: tr('Почему твой ответ не подходит', 'Por qué tu respuesta no vale'),
                  body: specificWrongReason?.isNotEmpty == true
                      ? specificWrongReason!
                      : tr('Вариант «${answers[wrongAnswer!]}» противоречит условию или правилу ниже. '
                            'Не запоминай только букву ответа: найди ключевое условие и примени правило.',
                          'La opción «${answers[wrongAnswer!]}» contradice la condición o la norma de abajo. '
                            'No memorices la letra: busca la condición clave y aplica la norma.'),
                  color: const Color(0xFFFFE8E4),
                ),
              ],
              const SizedBox(height: 10),
              _TeacherBlock(
                title: tr('Почему именно так', 'Por qué es así'),
                body: explanation?.isNotEmpty == true
                    ? explanation!
                    : tr('Для этого вопроса в исходной базе нет отдельного комментария. '
                          'Запомни смысл правильного варианта: «$correct». '
                          'При повторе сначала выдели, о каком участнике движения, знаке или условии спрашивают, '
                          'и только потом сравни варианты.',
                        'Esta pregunta no tiene comentario propio. '
                          'Quédate con el sentido de la respuesta correcta: «$correct». '
                          'Al repasar, fíjate primero en qué usuario, señal o condición se pregunta '
                          'y solo después compara las opciones.'),
                color: Colors.white,
              ),
              const SizedBox(height: 10),
              _TeacherBlock(
                title: tr('Как рассуждать на экзамене', 'Cómo razonar en el examen'),
                body: [
                  for (var index = 0; index < reasoning.length; index++)
                    '${index + 1}. ${reasoning[index]}',
                ].join('\n'),
                color: const Color(0xFFFFF3D5),
              ),
              if (question.memoryTip?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 10),
                _TeacherBlock(
                  title: tr('Как запомнить', 'Cómo recordarlo'),
                  body: question.memoryTip!,
                  color: _mint,
                ),
              ],
              if (!isEs && question.keyTermsEsRu.isNotEmpty) ...[
                const SizedBox(height: 10),
                _TeacherBlock(
                  title: 'Испанские термины',
                  body: question.keyTermsEsRu
                      .map((term) => '${term.es} — ${term.ru}')
                      .join('\n'),
                  color: Colors.white,
                ),
              ],
              if (question.needsLegalReview) ...[
                const SizedBox(height: 10),
                _TeacherBlock(
                  title: tr('Нужна дополнительная проверка', 'Pendiente de revisión'),
                  body:
                      question.reviewNote ??
                      tr('Формулировка зависит от меняющихся норм или статистики.',
                          'La respuesta depende de normas o estadísticas que cambian.'),
                  color: const Color(0xFFFFE8E4),
                ),
              ],
              if (editorial != null) ...[
                const SizedBox(height: 10),
                _TeacherBlock(
                  title: editorial.title,
                  body:
                      '${editorial.body}\n${tr('Источник', 'Fuente')}: ${editorial.source ?? 'DGT'}',
                  color: const Color(0xFFFFF3D5),
                ),
              ],
              const SizedBox(height: 16),
              if (onOpenLesson != null) ...[
                OutlinedButton.icon(
                  onPressed: onOpenLesson,
                  icon: const Icon(Icons.menu_book_rounded),
                  label: Text(
                    tr('Открыть урок по этому правилу', 'Abrir la lección de esta norma'),
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  wrongAnswer == null
                      ? tr('Понятно, вернуться к вопросу', 'Entendido, volver a la pregunta')
                      : tr('Понятно, попробую ещё раз', 'Entendido, lo intento otra vez'),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeacherBlock extends StatelessWidget {
  const _TeacherBlock({
    required this.title,
    required this.body,
    required this.color,
  });
  final String title;
  final String body;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            body,
            style: const TextStyle(color: _ink, fontSize: 15, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class EditorialNote {
  const EditorialNote({required this.title, required this.body, this.source});
  final String title;
  final String body;
  final String? source;
}

EditorialNote? editorialNoteFor(Question question) {
  final searchable = <String>[
    question.question,
    ...question.answers,
    question.explanation ?? '',
  ].join(' ').toLowerCase();
  if (searchable.contains('v-16') || searchable.contains('v16')) {
    return EditorialNote(
      title: tr('Актуализация правила V-16', 'Actualización: baliza V-16'),
      body: tr(
          'С 1 января 2026 года в Испании применяется подключённый маяк V-16, '
          'сертифицированный DGT. Вопросы о переходном периоде и выборе между '
          'маяком и треугольниками нужно считать историческими.',
          'Desde el 1 de enero de 2026 es obligatoria la baliza V-16 conectada '
          'y certificada por la DGT. Las preguntas sobre el periodo transitorio y '
          'la elección entre baliza y triángulos son ya históricas.'),
      source: 'DGT · dgt.es/v16',
    );
  }
  return null;
}

class AnswerTile extends StatelessWidget {
  const AnswerTile({
    super.key,
    required this.label,
    required this.text,
    required this.selected,
    required this.checked,
    required this.correct,
    required this.onTap,
  });
  final String label;
  final String text;
  final bool selected;
  final bool checked;
  final bool correct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    var borderColor = const Color(0xFFD9DED9);
    var background = Colors.white;
    if (selected) {
      borderColor = _green;
      background = _mint;
    }
    if (checked && correct) {
      borderColor = const Color(0xFF168455);
      background = const Color(0xFFE3F4EA);
    } else if (checked && selected && !correct) {
      borderColor = const Color(0xFFB83D32);
      background = const Color(0xFFFFE8E4);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: borderColor, width: 1.5),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected || (checked && correct) ? _green : _cream,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: selected || (checked && correct)
                          ? Colors.white
                          : _ink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 16,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ResultPage extends StatelessWidget {
  const ResultPage({
    super.key,
    required this.firstAttemptCorrect,
    required this.correctedAfterRetry,
    required this.total,
    required this.isExam,
    required this.passed,
  });
  final int firstAttemptCorrect;
  final int correctedAfterRetry;
  final int total;
  final bool isExam;
  final bool passed;

  @override
  Widget build(BuildContext context) {
    final errors = total - firstAttemptCorrect;
    final success = isExam ? passed : true;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Icon(
                success ? Icons.verified_rounded : Icons.school_rounded,
                color: success ? _green : const Color(0xFFB83D32),
                size: 72,
              ),
              const SizedBox(height: 22),
              Text(
                isExam
                    ? (passed ? tr('Экзамен сдан', '¡Aprobado!') : tr('Пока не сдан', 'Suspenso, de momento'))
                    : tr('Тренировка завершена', 'Práctica terminada'),
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w900,
                  fontSize: 36,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                tr('$firstAttemptCorrect из $total верно с первой попытки. '
                    'Ошибок: $errors. После разбора исправлено: $correctedAfterRetry.',
                    '$firstAttemptCorrect de $total correctas al primer intento. '
                    'Fallos: $errors. Corregidas tras repasar: $correctedAfterRetry.'),
                style: TextStyle(
                  color: _ink.withValues(alpha: .7),
                  fontSize: 18,
                  height: 1.45,
                ),
              ),
              if (isExam && !passed) ...[
                const SizedBox(height: 14),
                Text(
                  tr('Сложные вопросы получили повышенный приоритет и будут чаще встречаться в следующих тренировках.',
                      'Las preguntas difíciles tendrán prioridad y saldrán más en tus próximas prácticas.'),
                  style: const TextStyle(
                    color: _green,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                  ),
                ),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.home_rounded),
                  label: Text(
                    tr('На главный экран', 'Volver al inicio'),
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _AccountBlock extends StatelessWidget {
  const _AccountBlock({required this.onChanged});
  final VoidCallback onChanged;

  Future<void> _backToLogin(BuildContext context) async {
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const RootGate()),
      (_) => false,
    );
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Удалить мои данные?', '¿Eliminar mis datos?')),
        content: Text(tr(
          'Профиль, прогресс и код будут удалены с сервера и с этого устройства. Отменить нельзя.',
          'Se borrarán del servidor y de este dispositivo tu perfil, tu progreso y tu código. No se puede deshacer.',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Отмена', 'Cancelar'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB83D32)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Удалить всё', 'Eliminar todo')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await Account.instance.deleteEverything();
    if (!context.mounted) return;
    if (!done) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Не удалось удалить, попробуйте позже.', 'No se pudo borrar, inténtalo más tarde.'))),
      );
      return;
    }
    await _backToLogin(context);
  }

  @override
  Widget build(BuildContext context) {
    final acc = Account.instance;
    const title = TextStyle(fontWeight: FontWeight.w800, color: _ink);
    if (!acc.signedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('Прогресс хранится только на этом устройстве.', 'Tu progreso solo se guarda en este dispositivo.')),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('guest');
              acc.guest = false;
              if (context.mounted) await _backToLogin(context);
            },
            child: Text(tr('Войти и сохранять прогресс', 'Entrar y guardar mi progreso')),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (acc.method == 'google')
          Row(children: [
            const Text('G', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: Color(0xFF4285F4))),
            const SizedBox(width: 10),
            Expanded(child: Text(acc.email, style: const TextStyle(fontWeight: FontWeight.w700))),
          ])
        else if (acc.personalCode != null)
          _CodeTile(code: acc.personalCode!),        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            await acc.logout();
            if (context.mounted) await _backToLogin(context);
          },
          icon: const Icon(Icons.logout_rounded),
          label: Text(tr('Выйти', 'Cerrar sesión')),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _delete(context),
          style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
          icon: const Icon(Icons.delete_forever_rounded),
          label: Text(tr('Удалить мои данные', 'Eliminar mis datos')),
        ),
      ],
    );
  }
}


/// Lesson diagram: large card, opens a zoomable full-screen lightbox on tap.
class _DiagramCard extends StatelessWidget {
  const _DiagramCard({required this.asset});
  final String asset;

  void _open(BuildContext context) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'close',
      barrierColor: Colors.black.withValues(alpha: .82),
      transitionDuration: const Duration(milliseconds: 260),
      transitionBuilder: (_, anim, _, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)), child: child),
      ),
      pageBuilder: (context, _, _) => SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: const ColoredBox(color: Colors.transparent),
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 5,
                    child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset(asset, fit: BoxFit.contain)),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _ink),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(aspectRatio: 4 / 3, child: Image.asset(asset, fit: BoxFit.cover)),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.zoom_in_rounded, size: 18, color: _ink.withValues(alpha: .5)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      tr('Схема · нажми, чтобы увеличить', 'Esquema · pulsa para ampliar'),
                      style: TextStyle(color: _ink.withValues(alpha: .55), fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// "Check yourself" block inside a lesson: answer, see the result and the
/// explanation right away; answers count towards statistics.
class _InlineQuiz extends StatefulWidget {
  const _InlineQuiz({super.key, required this.questions, required this.progress});
  final List<Question> questions;
  final ProgressData progress;
  @override
  State<_InlineQuiz> createState() => _InlineQuizState();
}

class _InlineQuizState extends State<_InlineQuiz> {
  final Map<int, int> _picked = {};

  Future<void> _pick(int qi, int ai) async {
    if (_picked.containsKey(qi)) return;
    final q = widget.questions[qi];
    setState(() => _picked[qi] = ai);
    // read the lesson a minute ago: not exam conditions, so no effect on the prediction
    widget.progress.recordFirstAnswer(q.id, ai == q.correctIndex, counts: false);
    await AppBridge().saveProgress(widget.progress);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) return const SizedBox.shrink();
    final done = _picked.length;
    final right = _picked.entries.where((e) => widget.questions[e.key].correctIndex == e.value).length;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _green.withValues(alpha: .25), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: _amber, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.quiz_rounded, color: _ink, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('Проверь себя', 'Compruébalo'),
                  style: const TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  '$right/${widget.questions.length}',
                  key: ValueKey(done),
                  style: TextStyle(
                    color: done == widget.questions.length && right == done ? const Color(0xFF168455) : _ink.withValues(alpha: .5),
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var qi = 0; qi < widget.questions.length; qi++) ...[
            if (qi > 0) Divider(height: 28, color: _ink.withValues(alpha: .08)),
            _quizItem(qi),
          ],
          if (done == widget.questions.length) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: right == done ? const Color(0xFFE3F4EA) : const Color(0xFFFFF3D5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                right == done
                    ? tr('Отлично! Тема усвоена — можно идти дальше.', '¡Genial! Tema dominado: puedes seguir.')
                    : tr('Ошибки попадут в умную тренировку — вернёмся к ним позже.',
                        'Tus fallos irán a la práctica inteligente: volveremos a ellos.'),
                style: const TextStyle(color: _ink, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _quizItem(int qi) {
    final q = widget.questions[qi];
    final picked = _picked[qi];
    final answered = picked != null;
    final ok = picked == q.correctIndex;
    final useRu = !isEs && q.questionRu != null && q.answersRu.length == q.answers.length;
    final text = useRu ? q.questionRu! : q.question;
    final answers = useRu ? q.answersRu : q.answers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (q.image != null) ...[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset('assets/${q.image}', fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Text('${qi + 1}. $text', style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 16, height: 1.3)),
        const SizedBox(height: 10),
        for (var ai = 0; ai < answers.length; ai++)
          AnswerTile(
            label: String.fromCharCode(65 + ai),
            text: answers[ai],
            selected: picked == ai,
            checked: answered,
            correct: q.correctIndex == ai,
            onTap: answered ? null : () => _pick(qi, ai),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: !answered
              ? const SizedBox(width: double.infinity)
              : Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ok ? const Color(0xFFE3F4EA) : const Color(0xFFFFE8E4),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '${ok ? tr('Верно. ', 'Correcto. ') : tr('Неверно. ', 'Incorrecto. ')}${q.teacherExplanation ?? ''}',
                    style: const TextStyle(color: _ink, height: 1.4),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Previous / next lesson, across sections.
class _LessonNav extends StatelessWidget {
  const _LessonNav({required this.data, required this.lesson, required this.progress});
  final StudyData data;
  final Lesson lesson;
  final ProgressData progress;

  void _go(BuildContext context, Lesson target) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, _, _) => LessonPage(data: data, lesson: target, progress: progress),
        transitionsBuilder: (_, anim, _, child) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween(begin: const Offset(.06, 0), end: Offset.zero)
                .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = data.lessons;
    final i = list.indexWhere((l) => l.id == lesson.id);
    final prev = i > 0 ? list[i - 1] : null;
    final next = i >= 0 && i < list.length - 1 ? list[i + 1] : null;
    String? nextSection;
    if (next != null && next.sectionId != lesson.sectionId) {
      nextSection = data.sections.firstWhere((s) => s.id == next.sectionId).title;
    }
    final prevBtn = prev == null ? null : OutlinedButton(
              onPressed: () => _go(context, prev),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.chevron_left_rounded),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(tr('Предыдущий', 'Anterior'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: _ink.withValues(alpha: .55))),
                        Text(prev.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                      ],
                    ),
                  ),
                ],
              ),
            );
    final nextBtn = next == null ? null : FilledButton(
              onPressed: () => _go(context, next),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          nextSection != null
                              ? tr('Следующая тема: $nextSection', 'Siguiente tema: $nextSection')
                              : tr('Следующий урок', 'Siguiente lección'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: .8)),
                        ),
                        Text(next.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            );
    return LayoutBuilder(builder: (context, c) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      if (c.maxWidth < 480 * scale) {
        // Narrow phone / large font: full-width buttons, next on top.
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ?nextBtn,
          if (prevBtn != null && nextBtn != null) const SizedBox(height: 10),
          ?prevBtn,
        ]);
      }
      return Row(children: [
        if (prevBtn != null) Expanded(child: prevBtn),
        if (prevBtn != null && nextBtn != null) const SizedBox(width: 10),
        if (nextBtn != null) Expanded(flex: 2, child: nextBtn),
      ]);
    });
  }
}


/// The lesson's mini-story, shown first: a real-life case to remember the rule by.
class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1D6B57), Color(0xFF2B8C71)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: _green.withValues(alpha: .22), blurRadius: 22, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🚗', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Text(
                tr('Случай на дороге', 'Pasó de verdad'),
                style: TextStyle(color: Colors.white.withValues(alpha: .85), fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: .5),
              ),
            ],
          ),
          const SizedBox(height: 8),
          WordSafeText(text, style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.45, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// The one-line association to remember.
class _MemoryCard extends StatelessWidget {
  const _MemoryCard({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _amber, width: 2),
      ),
      child: Row(
        children: [
          const Text('💡', style: TextStyle(fontSize: 26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Запомни', 'Recuerda'),
                    style: TextStyle(color: _ink.withValues(alpha: .55), fontWeight: FontWeight.w800, fontSize: 12.5)),
                const SizedBox(height: 2),
                WordSafeText(text, style: const TextStyle(color: _ink, fontSize: 19, fontWeight: FontWeight.w800, height: 1.25)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class _LessonHero extends StatelessWidget {
  const _LessonHero({required this.lesson, required this.section, required this.pos, required this.total});
  final Lesson lesson;
  final TextbookSection section;
  final int pos, total;

  static const _kicker = TextStyle(color: Color(0xFF9BE3C4), fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1.4);
  static TextStyle _title(bool wide) =>
      TextStyle(color: Colors.white, fontSize: wide ? 38 : 28, fontWeight: FontWeight.w800, height: 1.08, letterSpacing: -1);
  static const _titleEs = TextStyle(fontWeight: FontWeight.w700);
  static String _kickerText(TextbookSection section, int pos, int total) =>
      '${section.title.toUpperCase()} · ${tr('УРОК', 'LECCIÓN')} $pos/$total';

  /// Expanded header height that fits the (possibly multi-line) title on narrow
  /// phones / large fonts, never below the original 280.
  static double heightFor(BuildContext context, Lesson lesson, TextbookSection section, int pos, int total) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 760;
    if (wide) return 280;
    final scaler = MediaQuery.textScalerOf(context);
    final w = size.width - 44;
    double h(String t, TextStyle st, [int? maxLines]) {
      final tp = TextPainter(
        text: TextSpan(text: t, style: const TextStyle(fontFamily: 'Manrope').merge(st)),
        textScaler: scaler, textDirection: TextDirection.ltr, maxLines: maxLines)..layout(maxWidth: w);
      final r = tp.height;
      tp.dispose();
      return r;
    }
    var total0 = 60 + h(_kickerText(section, pos, total), _kicker, 2) + 10 + h(lesson.title, _title(false)) + 14 + 6 + 22;
    if (!isEs && lesson.titleEs.isNotEmpty) total0 += 6 + h(lesson.titleEs, _titleEs.copyWith(fontSize: 14));
    return max(280, total0 + MediaQuery.paddingOf(context).top + 30);
  }
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _kickerText(section, pos, total),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _kicker,
        ),
        const SizedBox(height: 10),
        WordSafeText(lesson.title, style: _title(wide)),
        if (!isEs && lesson.titleEs.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(lesson.titleEs, style: TextStyle(color: Colors.white.withValues(alpha: .65), fontWeight: FontWeight.w700)),
        ],
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            width: 220,
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : pos / total,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: .15),
              color: const Color(0xFF3FD39A),
            ),
          ),
        ),
      ],
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F2A24), Color(0xFF16483C), Color(0xFF1D6B57)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 60, 22, 22),
              child: wide
                  ? Row(
                      children: [
                        Expanded(child: text),
                        const SizedBox(width: 24),
                        SizedBox(
                          width: 300,
                          height: 190,
                          child: ClipRRect(borderRadius: BorderRadius.circular(24), child: _FloatingArt(asset: sectionArt(lesson.sectionId))),
                        ),
                      ],
                    )
                  : Align(alignment: Alignment.bottomLeft, child: text),
            ),
          ),
        ),
      ),
    );
  }
}

/// Practice hub: smart practice, by topic, my mistakes, exam simulation.
class PracticeHubPage extends StatefulWidget {
  const PracticeHubPage({super.key, required this.data, required this.progress});
  final StudyData data;
  final ProgressData progress;
  @override
  State<PracticeHubPage> createState() => _PracticeHubPageState();
}

class _PracticeHubPageState extends State<PracticeHubPage> {
  @override
  void initState() {
    super.initState();
    Usage.track('practice_open', '', true);
  }

  List<Question> get _all => widget.data.examQuestions;

  List<Question> get _mistakes => _all.where((q) {
    final p = widget.progress.questions[q.id];
    return p != null && p.sessions > 0 && p.box == 0;
  }).toList();

  Future<void> _run(List<Question> questions, {bool exam = false, String mode = ''}) async {
    if (questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Здесь пока нет вопросов.', 'Aquí aún no hay preguntas.'))),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamPage(questions: questions, progress: widget.progress, isExam: exam, studyData: widget.data, usageMode: mode),
      ),
    );
    if (mounted) setState(() {});
  }

  void _smart() => _run(adaptiveQuestionSelection(_all, widget.progress, 15), mode: 'smart');
  void _fix() {
    final m = _mistakes..shuffle();
    _run(m.take(15).toList(), mode: 'mistakes');
  }

  List<Question> _bySection(String sectionId) {
    final lessonIds = widget.data.lessons.where((l) => l.sectionId == sectionId).map((l) => l.id).toSet();
    return _all.where((q) => lessonIds.contains(q.primaryLessonId)).toList();
  }

  void _byTopic() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cream,
      constraints: const BoxConstraints(maxWidth: 900),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Выбери тему', 'Elige un tema'),
                    style: const TextStyle(color: _ink, fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Expanded(
                  child: GridView.builder(
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: .95,
                    ),
                    itemCount: widget.data.sections.length,
                    itemBuilder: (_, i) {
                      final s = widget.data.sections[i];
                      final qs = _bySection(s.id);
                      final answered = qs.where((q) => (widget.progress.questions[q.id]?.sessions ?? 0) > 0).length;
                      return _HoverCard(
                        onTap: () {
                          Navigator.pop(sheet);
                          final pick = [...qs]..shuffle();
                          _run(adaptiveQuestionSelection(pick, widget.progress, 10), mode: 'topic');
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: Image.asset(sectionArt(s.id), fit: BoxFit.cover)),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: _ink, fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 4),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(
                                      value: qs.isEmpty ? 0 : answered / qs.length,
                                      minHeight: 5,
                                      backgroundColor: _mint,
                                      color: _green,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text('$answered/${qs.length}',
                                      style: TextStyle(color: _ink.withValues(alpha: .5), fontSize: 11.5, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _topic(String sectionId) {
    final pick = [..._bySection(sectionId)]..shuffle();
    _run(adaptiveQuestionSelection(pick, widget.progress, 10), mode: 'topic');
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    final mistakes = _mistakes.length;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 860;
    final modes = [
      _Mode(Icons.psychology_rounded, tr('Умная тренировка', 'Práctica inteligente'),
          tr('15 вопросов. Чаще попадаются те, где ты ошибаешься.', '15 preguntas. Salen más las que fallas.'),
          const Color(0xFF1D6B57), _smart, image: 'assets/ui/hero_desk.jpg'),
      _Mode(Icons.grid_view_rounded, tr('По теме', 'Por tema'),
          tr('Выбери раздел ниже — 10 вопросов только по нему.', 'Elige un tema abajo: 10 preguntas solo de él.'),
          const Color(0xFF2F6FB0), _byTopic, image: 'assets/ui/tb/02_signs.jpg'),
      _Mode(Icons.healing_rounded, tr('Мои ошибки', 'Mis fallos'),
          mistakes == 0
              ? tr('Ошибок пока нет — отлично!', 'Sin fallos pendientes: ¡genial!')
              : tr('${qCount(mistakes)} ${mistakes % 10 == 1 && mistakes % 100 != 11 ? 'ждёт' : 'ждут'} исправления.', '${qCount(mistakes)} ${mistakes == 1 ? 'espera' : 'esperan'} tu revancha.'),
          const Color(0xFFD9534A), _fix, badge: mistakes, image: 'assets/ui/hero_city.jpg'),
    ];
    final sections = widget.data.sections;
    return Scaffold(
      backgroundColor: _cream,
      body: Backdrop(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: heroHeight(context, 300),
              backgroundColor: _night,
              foregroundColor: Colors.white,
              title: Text(tr('Практика', 'Práctica'), style: const TextStyle(fontWeight: FontWeight.w800)),
              actions: const [HomeAction()],
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                background: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0F2A24), Color(0xFF16483C), Color(0xFF1D6B57)],
                    ),
                  ),
                  child: SafeArea(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 60, 22, 22),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    WordSafeText(tr('Тренируйся в своём темпе', 'Practica a tu ritmo'),
                                        style: TextStyle(color: Colors.white, fontSize: wide ? 42 : 30, fontWeight: FontWeight.w800, height: 1.05, letterSpacing: -1.2)),
                                    const SizedBox(height: 8),
                                    Text(tr('Выбери, как повторять сегодня. Каждый ответ учит прогноз сдачи.', 'Elige cómo repasar hoy. Cada respuesta afina tu probabilidad de aprobar.'),
                                        style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 15, height: 1.4)),
                                    const SizedBox(height: 14),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        _chip('${p.questionsPresented}', tr('ответов', 'respuestas')),
                                        _chip('${(p.firstTryAccuracy * 100).round()}%', tr('верно с 1-й попытки', 'acierto al 1er intento')),
                                        _chip('$mistakes', tr('ошибок к исправлению', 'fallos por corregir')),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (wide) ...[
                                const SizedBox(width: 24),
                                SizedBox(
                                  width: 320,
                                  height: 210,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(28),
                                    child: const _FloatingArt(asset: 'assets/ui/hero_roundabout.jpg'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 24, 18, 8),
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < modes.length; i++) ...[
                                if (i > 0) const SizedBox(width: 14),
                                Expanded(child: Stagger(index: i, child: _ModeCard(mode: modes[i]))),
                              ],
                            ],
                          )
                        : Column(
                            children: [
                              for (var i = 0; i < modes.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Stagger(index: i, child: _ModeCard(mode: modes[i])),
                                ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 26, 18, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Мои результаты', 'Tus resultados'),
                            style: const TextStyle(color: _ink, fontSize: 24, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        ResultsPanel(progress: widget.progress, data: widget.data, onTopic: _topic),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 22, 18, 10),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 10,
                      children: [
                        Text(tr('Твои темы', 'Tus temas'),
                            style: const TextStyle(color: _ink, fontSize: 24, fontWeight: FontWeight.w800)),
                        Text(tr('нажми — 10 вопросов', 'pulsa: 10 preguntas'),
                            style: TextStyle(color: _ink.withValues(alpha: .5), fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(width > 1136 ? (width - 1100) / 2 + 18 : 18, 0, width > 1136 ? (width - 1100) / 2 + 18 : 18, 36),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 240,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: .92,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => Stagger(index: i + 3, child: _topicTile(sections[i])),
                  childCount: sections.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topicTile(TextbookSection s) {
    final qs = _bySection(s.id);
    var answered = 0, right = 0;
    for (final q in qs) {
      final pr = widget.progress.questions[q.id];
      if (pr == null || pr.sessions == 0) continue;
      answered++;
      right += pr.firstCorrect > 0 ? 1 : 0;
    }
    final acc = answered == 0 ? null : (right * 100 / answered).round();
    return _HoverCard(
      onTap: () => _topic(s.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(sectionArt(s.id), fit: BoxFit.cover),
                if (acc != null)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: acc >= 90 ? const Color(0xFF2E9E6A) : (acc >= 70 ? _amber : const Color(0xFFD9534A)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('$acc%', style: TextStyle(color: acc >= 70 && acc < 90 ? _ink : Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _ink, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: qs.isEmpty ? 0 : answered / qs.length,
                    minHeight: 5,
                    backgroundColor: _mint,
                    color: _green,
                  ),
                ),
                const SizedBox(height: 4),
                Text(tr('решено $answered из ${qs.length}', '$answered de ${qs.length} hechas'),
                    style: TextStyle(color: _ink.withValues(alpha: .5), fontSize: 11.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String value, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white.withValues(alpha: .16)),
    ),
    child: RichText(
      text: TextSpan(
        style: const TextStyle(fontFamily: 'Manrope', color: Colors.white),
        children: [
          TextSpan(text: '$value ', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          TextSpan(text: label, style: TextStyle(color: Colors.white.withValues(alpha: .7), fontSize: 13)),
        ],
      ),
    ),
  );
}

class _Mode {
  const _Mode(this.icon, this.title, this.text, this.color, this.onTap, {this.badge = 0, this.image});
  final String? image;
  final IconData icon;
  final String title, text;
  final Color color;
  final VoidCallback onTap;
  final int badge;
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.mode});
  final _Mode mode;
  @override
  Widget build(BuildContext context) {
    return _HoverCard(
      onTap: mode.onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 150,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (mode.image != null) Image.asset(mode.image!, fit: BoxFit.cover),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, mode.color.withValues(alpha: .55)],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  bottom: 12,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: mode.color,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .2), blurRadius: 10)],
                    ),
                    child: Icon(mode.icon, color: Colors.white, size: 24),
                  ),
                ),
                if (mode.badge > 0)
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: _amber, borderRadius: BorderRadius.circular(12)),
                      child: Text('${mode.badge}', style: const TextStyle(color: _ink, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(mode.title, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 19)),
                const SizedBox(height: 4),
                Text(mode.text, style: TextStyle(color: _ink.withValues(alpha: .62), height: 1.35)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(tr('Начать', 'Empezar'), style: TextStyle(color: mode.color, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded, color: mode.color, size: 18),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeTile extends StatefulWidget {
  const _HomeTile({
    required this.image,
    required this.colors,
    required this.kicker,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.dark = true,
  });
  final String image, kicker, title, subtitle;
  final List<Color> colors;
  final VoidCallback? onTap;
  final bool dark;
  @override
  State<_HomeTile> createState() => _HomeTileState();
}

class _HomeTileState extends State<_HomeTile> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final fg = widget.dark ? Colors.white : _ink;
    final imgW = MediaQuery.sizeOf(context).width < 400 ? 96.0 : 150.0;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        constraints: const BoxConstraints(minHeight: 118),
        transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: widget.colors),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: widget.colors.first.withValues(alpha: _hover ? .45 : .28), blurRadius: _hover ? 26 : 16, offset: const Offset(0, 8)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            child: Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [
                Padding(
                  padding: EdgeInsets.only(right: imgW),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(widget.kicker, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: fg.withValues(alpha: .7), fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1.4)),
                        const SizedBox(height: 4),
                        WordSafeText(widget.title, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 22, height: 1.1)),
                        const SizedBox(height: 4),
                        Text(widget.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: fg.withValues(alpha: .75), fontSize: 13.5)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: imgW,
                  child: ShaderMask(
                    shaderCallback: (r) => const LinearGradient(colors: [Colors.transparent, Colors.black], stops: [0, .35]).createShader(r),
                    blendMode: BlendMode.dstIn,
                    child: AnimatedScale(
                      scale: _hover ? 1.08 : 1,
                      duration: const Duration(milliseconds: 300),
                      child: Image.asset(widget.image, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


/// "Home" button for app bars: back to the main screen from anywhere.
class HomeAction extends StatelessWidget {
  const HomeAction({super.key, this.confirm = false});
  final bool confirm;
  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tr('На главную', 'Inicio'),
      icon: const Icon(Icons.home_rounded),
      onPressed: () async {
        if (confirm) {
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(tr('Выйти из экзамена?', '¿Salir del examen?')),
              content: Text(tr('Этот экзамен не будет засчитан.', 'Este examen no contará.')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Остаться', 'Seguir'))),
                FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Выйти', 'Salir'))),
              ],
            ),
          );
          if (ok != true) return;
        }
        if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      },
    );
  }
}


/// Counts active study time (input within the last minute) into [progress].
class StudyClock extends StatefulWidget {
  const StudyClock({super.key, required this.progress, required this.child});
  final ProgressData progress;
  final Widget child;
  @override
  State<StudyClock> createState() => _StudyClockState();
}

class _StudyClockState extends State<StudyClock> {
  Timer? _t;
  DateTime _lastInput = DateTime.now();
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 5), (_) {
      if (DateTime.now().difference(_lastInput) < const Duration(seconds: 60)) {
        widget.progress.addStudyTime(5);
        _pending += 5;
        if (_pending >= 60) _flush();
      }
    });
  }

  void _flush() {
    _pending = 0;
    AppBridge().saveProgress(widget.progress);
  }

  @override
  void dispose() {
    _t?.cancel();
    if (_pending > 0) _flush();
    super.dispose();
  }

  void _poke([_]) => _lastInput = DateTime.now();

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _poke,
    onPointerHover: _poke,
    onPointerSignal: _poke,
    onPointerMove: _poke,
    child: widget.child,
  );
}

// ---------------------------------------------------------------------------
// Statistics: home "Tu camino" (overall journey) and practice "Tus resultados".
// ---------------------------------------------------------------------------

String fmtDuration(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60;
  if (h > 0) return '$h h ${m.toString().padLeft(2, '0')} min';
  return '$m min';
}

List<DateTime> lastDays(int n) {
  final now = DateTime.now();
  return [for (var i = n - 1; i >= 0; i--) DateTime(now.year, now.month, now.day).subtract(Duration(days: i))];
}

/// 3D icon from assets/ui/icons with a Material fallback.
Widget stat3d(String name, IconData fallback, {double size = 44}) => Image.asset(
  'assets/ui/icons/$name.png',
  width: size,
  height: size,
  errorBuilder: (_, _, _) => Icon(fallback, size: size * .7, color: _green),
);

class _Bars extends CustomPainter {
  _Bars(this.values, this.t);
  final List<double> values;
  final double t;
  final bool highlightLast = true;
  @override
  void paint(Canvas canvas, Size size) {
    final maxV = values.fold<double>(1, (m, v) => v > m ? v : m);
    final w = size.width / values.length;
    for (var i = 0; i < values.length; i++) {
      final h = (values[i] / maxV) * (size.height - 4) * t;
      final last = highlightLast && i == values.length - 1;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * w + w * .18, size.height - h.clamp(3, size.height), w * .64, h.clamp(3, size.height)),
        const Radius.circular(5),
      );
      canvas.drawRRect(r, Paint()..color = last ? _amber : (values[i] > 0 ? const Color(0xFF3FD39A) : Colors.white.withValues(alpha: .15)));
    }
  }

  @override
  bool shouldRepaint(_Bars o) => o.t != t || o.values != values;
}

class _Line extends CustomPainter {
  _Line(this.values, this.t);
  final List<double?> values; // 0..1 or null (no data)
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = _ink.withValues(alpha: .07)
      ..strokeWidth = 1;
    for (final f in [0.0, .5, 1.0]) {
      final y = size.height * (1 - f);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final pass = size.height * (1 - 27 / 30); // DGT pass mark: 27 of 30
    final dash = Paint()
      ..color = _amber
      ..strokeWidth = 1.5;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, pass), Offset(x + 5, pass), dash);
    }
    final pts = <Offset>[];
    final dx = size.width / (values.length - 1);
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v != null) pts.add(Offset(i * dx, size.height * (1 - v * t)));
    }
    if (pts.isEmpty) return;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      path.cubicTo((a.dx + b.dx) / 2, a.dy, (a.dx + b.dx) / 2, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(path)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..shader = LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [_green.withValues(alpha: .28), _green.withValues(alpha: 0)],
    ).createShader(Offset.zero & size));
    canvas.drawPath(path, Paint()
      ..color = _green
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round);
    for (final p in pts) {
      canvas.drawCircle(p, 4.5, Paint()..color = Colors.white);
      canvas.drawCircle(p, 3, Paint()..color = _green);
    }
  }

  @override
  bool shouldRepaint(_Line o) => o.t != t;
}

/// Home: the overall journey.
class JourneyPanel extends StatelessWidget {
  const JourneyPanel({super.key, required this.progress, required this.data});
  final ProgressData progress;
  final StudyData? data;

  @override
  Widget build(BuildContext context) {
    final total = data?.examQuestions.length ?? 0;
    final ids = data?.examQuestions.map((q) => q.id).toSet() ?? <String>{};
    final seen = progress.questions.entries.where((e) => ids.contains(e.key) && e.value.sessions > 0).length;
    final mastered = progress.mastered;
    final lessons = data?.lessons ?? const <Lesson>[];
    final lessonsDone = data == null ? 0 : lessons.where((l) => lessonDone(data!, progress, l)).length;
    final days = lastDays(14);
    final bars = [for (final d in days) (progress.days[ProgressData.dayKey(d)]?.answered ?? 0).toDouble()];
    final week = days.skip(7).fold<int>(0, (s, d) => s + (progress.days[ProgressData.dayKey(d)]?.seconds ?? 0));
    final streak = progress.streakDays;
    final share = total == 0 ? 0.0 : seen / total;
    final est = data == null ? const PassEstimate(0, 0, 0, false) : estimatePass(data!, progress);
    final left = (total - seen).clamp(0, total);
    final perDay = 50;
    final motivation = seen == 0
        ? tr('Первый шаг — самый важный. Начни с урока или 15 вопросов.', 'El primer paso es el más importante: empieza con una lección o 15 preguntas.')
        : share >= .9
            ? tr('Почти весь банк пройден — ты готов к экзамену!', 'Has visto casi todo el banco: ¡estás listo!')
            : share >= .33
                ? tr('Уже больше трети пути! Осталось ${qCount(left)}.', '¡Ya llevas más de un tercio! Quedan ${qCount(left)}.')
                : tr('Осталось ${qCount(left)} — по $perDay в день, и за ${(left / perDay).ceil()} ${ruPlural((left / perDay).ceil(), 'день', 'дня', 'дней')} весь банк твой.',
                    'Quedan ${qCount(left)}: a $perDay al día, en ${(left / perDay).ceil()} ${(left / perDay).ceil() == 1 ? 'día' : 'días'} dominas el banco.');
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F2A24), Color(0xFF16483C), Color(0xFF1D6B57)],
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [BoxShadow(color: _night.withValues(alpha: .3), blurRadius: 26, offset: const Offset(0, 12))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Text(tr('Мой путь', 'Tu camino'),
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                Container(
                  padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    stat3d('flame', Icons.local_fire_department_rounded, size: 26),
                    const SizedBox(width: 4),
                    Text(tr('$streak дн. подряд', '$streak días seguidos'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: .1)),
              ),
              child: Row(children: [
                stat3d('target', Icons.track_changes_rounded, size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      est.hasData
                          ? tr('Вероятность сдать экзамен', 'Probabilidad de aprobar')
                          : tr('Вероятность сдачи появится после первых ответов', 'Tu probabilidad de aprobar aparecerá tras tus primeras respuestas'),
                      style: TextStyle(color: Colors.white.withValues(alpha: .8), fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    if (est.hasData)
                      Text(
                        tr('изучено ${(est.coverage * 100).toStringAsFixed(est.coverage < .1 ? 1 : 0)}% банка · точность ${(est.accuracy * 100).round()}%',
                            'has visto el ${(est.coverage * 100).toStringAsFixed(est.coverage < .1 ? 1 : 0)}% del banco · aciertas el ${(est.accuracy * 100).round()}%'),
                        style: TextStyle(color: Colors.white.withValues(alpha: .55), fontSize: 11.5),
                      ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: est.chance * t,
                        minHeight: 7,
                        backgroundColor: Colors.white.withValues(alpha: .12),
                        color: est.chance >= .7 ? const Color(0xFF3FD39A) : _amber,
                      ),
                    ),
                  ]),
                ),
                const SizedBox(width: 12),
                Text(
                  est.hasData ? '${(est.chance * 100 * t).round()}%' : '—',
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                SizedBox.square(
                  dimension: 112,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.square(
                        dimension: 112,
                        child: CircularProgressIndicator(
                          value: share * t,
                          strokeWidth: 10,
                          strokeCap: StrokeCap.round,
                          backgroundColor: Colors.white.withValues(alpha: .12),
                          color: const Color(0xFF3FD39A),
                        ),
                      ),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('${(share * 100 * t).round()}%',
                            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                        Text(tr('банка', 'del banco'), style: TextStyle(color: Colors.white.withValues(alpha: .65), fontSize: 12)),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _miniStat('book', Icons.menu_book_rounded, '$lessonsDone/${lessons.length}', tr('уроков', 'lecciones')),
                      _miniStat('check', Icons.verified_rounded, '${(mastered * t).round()}', tr('освоено', 'dominadas')),
                      _miniStat('brain', Icons.psychology_rounded, '${(seen * t).round()}/$total', tr('вопросов видел', 'preguntas vistas')),
                      _miniStat('time', Icons.schedule_rounded, fmtDuration(progress.studySeconds), tr('всего', 'en total')),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 2,
              children: [
                Text(tr('Активность, 14 дней', 'Actividad, 14 días'),
                    style: TextStyle(color: Colors.white.withValues(alpha: .7), fontWeight: FontWeight.w700, fontSize: 13)),
                Text(tr('за неделю ${fmtDuration(week)}', 'esta semana ${fmtDuration(week)}'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(height: 64, width: double.infinity, child: CustomPaint(painter: _Bars(bars, t))),
            const SizedBox(height: 14),
            Text(motivation, style: const TextStyle(color: Color(0xFF9BE3C4), fontWeight: FontWeight.w700, height: 1.35)),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String icon, IconData fb, String value, String label) => Container(
    width: 150,
    padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: .1)),
    ),
    child: Row(children: [
      stat3d(icon, fb, size: 34),
      const SizedBox(width: 8),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white.withValues(alpha: .6), fontSize: 11.5)),
        ]),
      ),
    ]),
  );
}

/// Practice: quality of answers.
class ResultsPanel extends StatelessWidget {
  const ResultsPanel({super.key, required this.progress, required this.data, required this.onTopic});
  final ProgressData progress;
  final StudyData data;
  final void Function(String sectionId) onTopic;

  @override
  Widget build(BuildContext context) {
    final days = lastDays(14);
    final acc = [
      for (final d in days)
        (progress.days[ProgressData.dayKey(d)]?.answered ?? 0) == 0
            ? null
            : progress.days[ProgressData.dayKey(d)]!.correct / progress.days[ProgressData.dayKey(d)]!.answered,
    ];
    // weakest topics (at least 3 answered)
    final weak = <(TextbookSection, double, int)>[];
    for (final s in data.sections) {
      final ids = data.lessons.where((l) => l.sectionId == s.id).map((l) => l.id).toSet();
      var n = 0, ok = 0;
      for (final q in data.examQuestions.where((q) => ids.contains(q.primaryLessonId))) {
        final p = progress.questions[q.id];
        if (p == null || p.sessions == 0) continue;
        n++;
        if (p.firstCorrect > 0) ok++;
      }
      if (n >= 3) weak.add((s, ok / n, n));
    }
    weak.sort((a, b) => a.$2.compareTo(b.$2));
    final avg = progress.questionsPresented == 0 ? 0 : progress.studySeconds ~/ progress.questionsPresented;
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final chart = _card(
      tr('Точность по дням', 'Acierto por día'),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 14, height: 3, color: _amber),
          const SizedBox(width: 6),
          Flexible(
            child: Text(tr('проходной уровень: 27 из 30 (90%)', 'nivel de aprobado: 27 de 30 (90%)'),
                style: TextStyle(color: _ink.withValues(alpha: .55), fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOutCubic,
          builder: (_, t, _) => SizedBox(
            height: 140,
            width: double.infinity,
            child: acc.every((v) => v == null)
                ? Center(child: Text(tr('Ответь на несколько вопросов — здесь появится график.', 'Responde unas preguntas y aquí verás tu gráfica.'),
                    textAlign: TextAlign.center, style: TextStyle(color: _ink.withValues(alpha: .5))))
                : CustomPaint(painter: _Line(acc, t)),
          ),
        ),
      ]),
    );
    final facts = _card(
      tr('Рекорды', 'Récords'),
      Column(children: [
        _fact('trophy', Icons.emoji_events_rounded, '${progress.bestRun}', tr('лучшая серия верных ответов', 'mejor racha de aciertos')),
        _fact('target', Icons.track_changes_rounded, '${(progress.firstTryAccuracy * 100).round()}%', tr('верно с первой попытки', 'acierto al primer intento')),
        _fact('time', Icons.timer_rounded, '${avg}s', tr('в среднем на вопрос', 'de media por pregunta')),
        _fact('chart', Icons.bar_chart_rounded, '${progress.examsPassed}/${progress.examsCompleted}', tr('экзаменов сдано', 'exámenes aprobados')),
        _fact('brain', Icons.psychology_rounded, '${progress.toConfirm}', tr('на перепроверке — вернутся в тренировке', 'por confirmar: volverán en la práctica')),
      ]),
    );
    final weakCard = _card(
      tr('Слабые места', 'Tus puntos débiles'),
      weak.isEmpty
          ? Text(tr('Пока мало данных. Ответь хотя бы на 3 вопроса темы.', 'Aún hay pocos datos: responde al menos 3 preguntas de un tema.'),
              style: TextStyle(color: _ink.withValues(alpha: .55)))
          : Column(children: [
              for (final w in weak.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(10),
                        child: Image.asset(sectionArt(w.$1.id), width: 46, height: 46, fit: BoxFit.cover)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(w.$1.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: w.$2, minHeight: 6, backgroundColor: const Color(0xFFFFE8E4),
                            color: w.$2 >= .9 ? const Color(0xFF2E9E6A) : (w.$2 >= .7 ? _amber : const Color(0xFFD9534A)),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Text('${(w.$2 * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                    IconButton(onPressed: () => onTopic(w.$1.id), icon: const Icon(Icons.play_circle_fill_rounded, color: _green)),
                  ]),
                ),
            ]),
    );
    if (wide) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 5, child: chart),
        const SizedBox(width: 14),
        Expanded(flex: 4, child: Column(children: [facts, const SizedBox(height: 14), weakCard])),
      ]);
    }
    return Column(children: [chart, const SizedBox(height: 12), facts, const SizedBox(height: 12), weakCard]);
  }

  Widget _card(String title, Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: [BoxShadow(color: _ink.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      child,
    ]),
  );

  Widget _fact(String icon, IconData fb, String value, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(children: [
      stat3d(icon, fb, size: 38),
      const SizedBox(width: 10),
      Text(value, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 20)),
      const SizedBox(width: 8),
      Expanded(child: Text(label, style: TextStyle(color: _ink.withValues(alpha: .6)))),
    ]),
  );
}


/// Everything the exam asks about this lesson, as a compact checklist.
class _FactsCard extends StatefulWidget {
  const _FactsCard({required this.facts});
  final List<String> facts;
  @override
  State<_FactsCard> createState() => _FactsCardState();
}

class _FactsCardState extends State<_FactsCard> {
  bool _open = true;
  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF2F6FB0);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: _ink.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 5),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => setState(() => _open = !_open),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(color: accent.withValues(alpha: .1), borderRadius: BorderRadius.circular(8)),
                            child: const Icon(Icons.fact_check_rounded, size: 16, color: accent),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text.rich(
                              TextSpan(children: [
                                TextSpan(text: tr('ЧТО СПРОСЯТ НА ЭКЗАМЕНЕ', 'LO QUE TE PREGUNTARÁN'),
                                    style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                                TextSpan(
                                  text: '  ·  ${tr('${widget.facts.length}\u00a0${ruPlural(widget.facts.length, 'факт', 'факта', 'фактов')}', '${widget.facts.length}\u00a0${widget.facts.length == 1 ? 'dato' : 'datos'}')}',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ]),
                              style: const TextStyle(color: accent, fontSize: 12.5),
                            ),
                          ),
                          AnimatedRotation(
                            turns: _open ? .5 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: const Icon(Icons.expand_more_rounded, color: accent),
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    child: !_open
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                            child: Column(
                              children: [
                                for (final f in widget.facts)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(top: 1, right: 10),
                                          child: Text(emojiFor(f), style: const TextStyle(fontSize: 17)),
                                        ),
                                        Expanded(child: WordSafeText(f, style: const TextStyle(color: _ink, height: 1.45, fontSize: 15))),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
          ),
          Positioned(left: 0, top: 0, bottom: 0, width: 5, child: ColoredBox(color: accent)),
        ],
      ),
    );
  }
}


/// Call to action at the end of a lesson.
class _QuizCta extends StatelessWidget {
  const _QuizCta({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    final minutes = (count / 3).ceil();
    final button = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(tr('Начать', 'Empezar'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        const SizedBox(width: 6),
        const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
      ]),
    );
    return _HoverCard(
      onTap: onTap,
      highlight: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFFFFF3D5), Colors.white]),
        ),
        child: LayoutBuilder(builder: (context, c) {
          // Side-by-side only when the text column keeps enough room; otherwise
          // the button goes under the text so words never break mid-word.
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final wide = c.maxWidth >= 460 * scale;
          final text = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Проверь, что запомнил', 'Comprueba lo que has aprendido'),
                  style: const TextStyle(color: _ink, fontSize: 19, fontWeight: FontWeight.w800, height: 1.2)),
              const SizedBox(height: 4),
              Text(
                tr('${qCount(count)} по уроку · около\u00a0${minutes == 1 ? 'минуты' : '$minutes\u00a0${ruPlural(minutes, 'минуты', 'минут', 'минут')}'}',
                    '${qCount(count)} de la lección · ${minutes == 1 ? 'un\u00a0minuto' : 'unos\u00a0$minutes\u00a0minutos'}'),
                style: TextStyle(color: _ink.withValues(alpha: .6)),
              ),
            ],
          );
          final header = Row(
            children: [
              stat3d('target', Icons.quiz_rounded, size: wide ? 60 : 44),
              SizedBox(width: wide ? 14 : 12),
              Expanded(child: text),
            ],
          );
          if (wide) return Row(children: [Expanded(child: header), const SizedBox(width: 12), button]);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [header, const SizedBox(height: 12), button],
          );
        }),
      ),
    );
  }
}

Future<void> showLessonQuiz(
  BuildContext context, {
  required StudyData data,
  required Lesson lesson,
  required ProgressData progress,
  required List<Question> pool,
}) {
  final qs = adaptiveQuestionSelection(pool, progress, 6);
  Usage.track('lesson_quiz', lesson.id);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'quiz',
    barrierColor: _night.withValues(alpha: .7),
    transitionDuration: const Duration(milliseconds: 300),
    transitionBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child),
    ),
    pageBuilder: (ctx, _, _) => _LessonQuizDialog(data: data, lesson: lesson, progress: progress, questions: qs),
  );
}

class _LessonQuizDialog extends StatefulWidget {
  const _LessonQuizDialog({required this.data, required this.lesson, required this.progress, required this.questions});
  final StudyData data;
  final Lesson lesson;
  final ProgressData progress;
  final List<Question> questions;
  @override
  State<_LessonQuizDialog> createState() => _LessonQuizDialogState();
}

class _LessonQuizDialogState extends State<_LessonQuizDialog> {
  int _i = 0;
  int? _picked;
  int _right = 0;
  bool _done = false;

  Question get _q => widget.questions[_i];

  bool _retry = false;

  Future<void> _pick(int a) async {
    if (_picked != null) return;
    final ok = a == _q.correctIndex;
    setState(() {
      _picked = a;
      if (ok && !_retry) _right++;
    });
    if (_retry) {
      ok
          ? widget.progress.recordRetryCorrect(_q.id, counts: false)
          : widget.progress.recordRetryWrong(_q.id, counts: false);
    } else {
      // lesson check: straight after reading the theory, so no effect on the prediction
      widget.progress.recordFirstAnswer(_q.id, ok, counts: false);
    }
    await AppBridge().saveProgress(widget.progress);
  }

  void _tryAgain() => setState(() {
    _picked = null;
    _retry = true;
  });

  void _next() => setState(() {
    _retry = false;
    if (_i < widget.questions.length - 1) {
      _i++;
      _picked = null;
    } else {
      _done = true;
    }
  });

  Lesson? get _nextLesson {
    final l = widget.data.lessons;
    final k = l.indexWhere((x) => x.id == widget.lesson.id);
    return k >= 0 && k < l.length - 1 ? l[k + 1] : null;
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Material(
          color: _cream,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 620, maxHeight: h * .92),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(position: Tween(begin: const Offset(.08, 0), end: Offset.zero).animate(a), child: c),
              ),
              child: _done ? _finish() : _question(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _top() => Container(
    color: _night,
    padding: const EdgeInsets.fromLTRB(18, 12, 8, 12),
    child: Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.lesson.title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Row(children: [
            for (var k = 0; k < widget.questions.length; k++)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.only(right: 4),
                  height: 5,
                  decoration: BoxDecoration(
                    color: k < _i || _done || (k == _i && _picked != null)
                        ? const Color(0xFF3FD39A)
                        : (k == _i ? _amber : Colors.white.withValues(alpha: .2)),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
          ]),
        ]),
      ),
      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: Colors.white)),
    ]),
  );

  Widget _question() {
    final q = _q;
    final useRu = !isEs && q.questionRu != null && q.answersRu.length == q.answers.length;
    final answers = useRu ? q.answersRu : q.answers;
    final ok = _picked == q.correctIndex;
    return Column(
      key: ValueKey(_i),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _top(),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (q.image != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 230),
                    child: Image.asset('assets/${q.image}', fit: BoxFit.cover, width: double.infinity,
                        errorBuilder: (_, _, _) => const SizedBox.shrink()),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Text(useRu ? q.questionRu! : q.question,
                  style: const TextStyle(color: _ink, fontSize: 19, fontWeight: FontWeight.w800, height: 1.3)),
              const SizedBox(height: 12),
              for (var a = 0; a < answers.length; a++)
                AnswerTile(
                  label: String.fromCharCode(65 + a),
                  text: answers[a],
                  selected: _picked == a,
                  checked: _picked != null,
                  correct: q.correctIndex == a,
                  onTap: _picked == null ? () => _pick(a) : null,
                ),
              AnimatedSize(
                duration: const Duration(milliseconds: 280),
                child: _picked == null
                    ? const SizedBox(width: double.infinity)
                    : Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: ok ? const Color(0xFFE3F4EA) : const Color(0xFFFFE8E4),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(ok ? tr('🎉 Верно!', '🎉 ¡Correcto!') : tr('🤔 Не совсем', '🤔 No exactamente'),
                              style: TextStyle(color: ok ? const Color(0xFF168455) : const Color(0xFFB83D32), fontWeight: FontWeight.w800, fontSize: 16)),
                          const SizedBox(height: 4),
                          Text(q.teacherExplanation ?? '', style: const TextStyle(color: _ink, height: 1.45)),
                        ]),
                      ),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (_picked != null && !ok) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _tryAgain,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          foregroundColor: const Color(0xFFB83D32),
                          side: const BorderSide(color: Color(0xFFB83D32), width: 1.4),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: const Icon(Icons.replay_rounded),
                        label: Text(tr('Исправить', 'Corregir'), style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: _picked == null ? null : _next,
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      child: Text(
                        _i < widget.questions.length - 1 ? tr('Дальше', 'Siguiente') : tr('Результат', 'Ver resultado'),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
              if (_picked != null && !ok)
                TextButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Text('📖'),
                  label: Text(tr('Вернуться к теории', 'Volver a la teoría'), style: TextStyle(color: _ink.withValues(alpha: .7), fontWeight: FontWeight.w700)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _finish() {
    final n = widget.questions.length;
    final great = _right == n;
    final good = _right >= (n * .7).ceil();
    final next = _nextLesson;
    return SingleChildScrollView(
      key: const ValueKey('done'),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.elasticOut,
          builder: (_, v, child) => Transform.scale(scale: .4 + .6 * v, child: Transform.rotate(angle: (1 - v) * .4, child: child)),
          child: stat3d(good ? 'trophy' : 'brain', Icons.emoji_events_rounded, size: 130),
        ),
        const SizedBox(height: 10),
        Text(
          great ? tr('Молодец! Всё верно!', '¡Bien hecho! ¡Todo correcto!')
              : good ? tr('Отлично, почти идеально!', '¡Muy bien, casi perfecto!')
              : tr('Неплохо — ещё разок закрепим', 'No está mal: vamos a afianzarlo'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: _ink, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -.6),
        ),
        const SizedBox(height: 6),
        Text('$_right / $n', style: TextStyle(color: good ? const Color(0xFF168455) : const Color(0xFFB07A00), fontSize: 40, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        if (next != null && good)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              const Text('😉', style: TextStyle(fontSize: 30)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('Дальше тебя ждёт', 'Te espera'), style: TextStyle(color: _ink.withValues(alpha: .55), fontWeight: FontWeight.w700, fontSize: 13)),
                  Text(next.title, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 17)),
                ]),
              ),
            ]),
          ),
        const SizedBox(height: 16),
        if (next != null && good)
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => LessonPage(data: widget.data, lesson: next, progress: widget.progress)),
              );
            },
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(tr('Поехали дальше', 'Siguiente lección'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
        if (!good)
          FilledButton.icon(
            onPressed: () => setState(() {
              _i = 0;
              _picked = null;
              _right = 0;
              _done = false;
              widget.questions.shuffle();
            }),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            icon: const Icon(Icons.replay_rounded),
            label: Text(tr('Пройти ещё раз', 'Repetir'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
        const SizedBox(height: 8),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Вернуться к уроку', 'Volver a la lección'))),
      ]),
    );
  }
}

/// A fitting emoji for a rule/fact line (keyword match in Spanish or Russian).
const List<(String, String)> _emojiRules = [
  ('alcohol|copa|cerveza|vino|алкогол|бокал|пив|tasa', '🍷'),
  ('droga|cannabis|наркот|sustancia', '💊'),
  ('medicament|лекарств|fármaco', '💊'),
  ('sueño|fatiga|cansancio|descans|усталост|сон|засып', '😴'),
  ('móvil|teléfono|телефон|pantalla|экран|auricular|наушник', '📱'),
  ('peatón|peatones|пешеход|acera|тротуар', '🚶'),
  ('bicicleta|ciclista|ciclo|велосипед|велодорож', '🚲'),
  ('vmp|patinete|самокат|movilidad personal', '🛴'),
  ('ciclomotor|мопед', '🛵'),
  ('motocicl|moto |motorista|мотоцикл', '🏍️'),
  ('camión|camion|mercancía|грузов|фур|remolque|прицеп', '🚚'),
  ('autobús|autobus|bus|автобус', '🚌'),
  ('tranvía|tren|ferrocarril|paso a nivel|трамва|поезд|переезд', '🚆'),
  ('ambulancia|emergencia|prioritario|bomberos|скорая|спецтранспорт|экстренн', '🚑'),
  ('agente|policía|guardia civil|регулировщик|полиц|агент', '👮'),
  ('niño|niña|menor|infantil|sri|ребён|ребен|дет', '👶'),
  ('cinturón|ремен|ремн', '🔒'),
  ('airbag|подушк', '🎈'),
  ('casco|шлем', '⛑️'),
  ('neumático|rueda|шин|колес|протектор|dibujo', '🛞'),
  ('freno|frenar|frenada|тормоз|abs', '🛑'),
  ('velocidad|km/h|скорост|límite|лимит', '⏱️'),
  ('distancia|metros|дистанц|метр', '📏'),
  ('adelant|обгон', '↗️'),
  ('glorieta|rotonda|кольц|круговое', '🔄'),
  ('semáforo|светофор|ámbar|amarillo|rojo|verde|красн|зелён|жёлт', '🚦'),
  ('stop|ceda|уступ|prioridad|preferencia|приоритет', '⚠️'),
  ('señal|знак|panel|табличк', '🪧'),
  ('marca vial|línea|разметк|линия|линии|cebreado', '〰️'),
  ('aparcar|estacion|parada|стоянк|парков|останов', '🅿️'),
  ('autopista|autovía|автомагистрал|carril|полос', '🛣️'),
  ('túnel|тоннел|туннел', '🚇'),
  ('noche|ночь|ночью|alumbrado|luz|luces|фар|свет', '💡'),
  ('niebla|туман', '🌫️'),
  ('lluvia|mojad|aquaplaning|дожд|мокр', '🌧️'),
  ('nieve|hielo|cadenas|снег|лёд|лед|гололёд', '❄️'),
  ('viento|ветер', '💨'),
  ('multa|sanción|euros|штраф', '💶'),
  ('punto|балл', '⭐'),
  ('permiso|licencia|carné|права|удостоверен', '🪪'),
  ('itv|техосмотр|revisión|mantenimiento|обслужив', '🔧'),
  ('seguro|страхов', '📄'),
  ('accidente|colisión|choque|авари|дтп|столкнов', '💥'),
  ('herido|auxilio|socorr|112|pas|помощ|пострадав', '🩹'),
  ('baliza|v-16|triángulo|треугольник|маяк', '🔶'),
  ('combustible|consumo|emisiones|eficiente|расход|выброс|экологи|zbe', '🌱'),
  ('animal|ciervo|jabalí|животн|кабан', '🦌'),
  ('marcha atrás|задн', '↩️'),
  ('giro|girar|поворот|разворот|cambio de sentido', '↪️'),
  ('cruce|intersección|перекрёст|перекрест', '✖️'),
  ('pendiente|cuesta|bajada|уклон|спуск|подъём', '⛰️'),
  ('carga|груз|masa|toneladas|тонн', '⚖️'),
  ('edad|años|лет|возраст', '🎂'),
];

String emojiFor(String text) {
  final t = text.toLowerCase();
  for (final (pattern, emoji) in _emojiRules) {
    for (final k in pattern.split('|')) {
      if (t.contains(k)) return emoji;
    }
  }
  return '👉';
}


/// The kitten behind the wheel: wobbles while waiting, hops when it drives on.
class _DrivingCat extends StatelessWidget {
  const _DrivingCat({required this.pulse, required this.hop});
  final Animation<double> pulse;
  final int hop;
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(hop),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1300),
      builder: (_, t, child) {
        // a few bounces while travelling
        final travelling = hop > 0 && t < 1;
        final bounce = travelling ? (sin(t * pi * 4).abs() * 10 * (1 - t)) : 0.0;
        return Transform.translate(offset: Offset(0, -bounce), child: child);
      },
      child: AnimatedBuilder(
        animation: pulse,
        builder: (_, child) => Transform.rotate(angle: (pulse.value - .5) * .16, child: child),
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: _amber, width: 3),
            boxShadow: [BoxShadow(color: _amber.withValues(alpha: .45), blurRadius: 16, spreadRadius: 2)],
          ),
          child: ClipOval(child: Image.asset('assets/tanyakoche_icon.png', fit: BoxFit.cover)),
        ),
      ),
    );
  }
}

/// Honest pass estimate: chance of at most 3 errors in a random 30-question
/// exam drawn from the whole bank, using per-question history, per-topic
/// accuracy for unseen questions, and a ~45% baseline for unstudied topics.
class PassEstimate {
  const PassEstimate(this.chance, this.coverage, this.accuracy, this.hasData);
  final double chance, coverage, accuracy;
  final bool hasData;
}

PassEstimate estimatePass(StudyData data, ProgressData p) {
  final bank = data.examQuestions;
  if (bank.isEmpty) return const PassEstimate(0, 0, 0, false);
  final lessonSection = {for (final l in data.lessons) l.id: l.sectionId};
  final secN = <String, int>{}, secOk = <String, double>{};
  var seen = 0, okSum = 0.0, nSum = 0;
  for (final q in bank) {
    final h = p.questions[q.id];
    if (h == null || h.sessions == 0) continue;
    final sec = lessonSection[q.primaryLessonId] ?? '';
    final ok = (h.firstCorrect + .5 * h.retryCorrections).clamp(0, h.sessions).toDouble();
    secN[sec] = (secN[sec] ?? 0) + h.sessions;
    secOk[sec] = (secOk[sec] ?? 0) + ok;
    seen++;
    okSum += ok;
    nSum += h.sessions;
  }
  const base = .45;
  var sumP = 0.0;
  for (final q in bank) {
    final h = p.questions[q.id];
    final sec = lessonSection[q.primaryLessonId] ?? '';
    double pi;
    if (h != null && h.sessions > 0) {
      pi = h.knowChance;
    } else if ((secN[sec] ?? 0) > 0) {
      // studied topic, unseen question: topic accuracy, slightly discounted
      pi = ((secOk[sec]! + base * 3) / (secN[sec]! + 3)) * .92;
    } else {
      pi = base;
    }
    sumP += pi;
  }
  final pBar = (sumP / bank.length).clamp(0.0, 1.0);
  var chance = 0.0;
  for (var e = 0; e <= 3; e++) {
    chance += _combination(30, e) * pow(1 - pBar, e) * pow(pBar, 30 - e);
  }
  if (p.examsCompleted > 0) {
    final w = (p.examsCompleted * .1).clamp(0.0, .3);
    chance = chance * (1 - w) + (p.examsPassed / p.examsCompleted) * w;
  }
  return PassEstimate(chance.clamp(0.0, 1.0), seen / bank.length, nSum == 0 ? 0 : okSum / nSum, nSum > 0);
}


/// Personal code: tap to copy, button to share.
class _CodeTile extends StatelessWidget {
  const _CodeTile({required this.code});
  final String code;

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Код скопирован', 'Código copiado'))));
  }

  Future<void> _share(BuildContext context) async {
    final text = tr(
      'Мой код для Teórico DGT: $code\nhttps://coche.listoya.es',
      'Mi código de Teórico DGT: $code\nhttps://coche.listoya.es',
    );
    final ok = await shareText(text);
    if (!ok && context.mounted) {
      Clipboard.setData(ClipboardData(text: text));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Текст с кодом скопирован — вставь его в мессенджер', 'Texto con el código copiado: pégalo donde quieras'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('Твой личный код — нажми, чтобы скопировать', 'Tu código personal: pulsa para copiarlo'),
          style: TextStyle(color: _ink.withValues(alpha: .6))),
      const SizedBox(height: 8),
      Material(
        color: _night,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _copy(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(children: [
              const Icon(Icons.key_rounded, color: _amber),
              const SizedBox(width: 12),
              Expanded(
                child: Text(code, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 3)),
              ),
              const Icon(Icons.copy_rounded, color: Colors.white70, size: 20),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => _share(context),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        icon: const Icon(Icons.ios_share_rounded),
        label: Text(tr('Поделиться / отправить себе', 'Compartir / enviármelo')),
      ),
    ]);
  }
}

/// "How everything works" guide.
class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  List<(String, String?, String, String, List<String>)> get _sections => [
    ('book', 'assets/ui/tb/cover.jpg', tr('Учебник', 'Temario'),
        tr('116 уроков в 19 темах. Каждый урок построен одинаково, чтобы запоминалось легко:', '116 lecciones en 19 temas. Todas siguen el mismo esquema para que se queden:'),
        [
          tr('📏 Правило — основа темы: коротко и без воды.', '📏 La norma: la base del tema, breve y sin paja.'),
          tr('✅ Что спросят на экзамене — список фактов, собранный из всех вопросов урока. Прочитал его — сможешь ответить на любой вопрос темы.', '✅ Lo que te preguntarán: datos sacados de todas las preguntas de la lección. Si lo lees, podrás responder cualquier pregunta del tema.'),
          tr('🚗 Случай на дороге — короткая история с последствиями, чтобы правило запомнилось.', '🚗 Pasó de verdad: una historia corta con consecuencias para que la norma se quede.'),
          tr('⚠️ Ловушка экзамена и 💡 Запомни — где чаще ошибаются и короткая ассоциация.', '⚠️ Trampa del examen y 💡 Recuerda: dónde se falla y una asociación corta.'),
          tr('🎯 Проверь, что запомнил — 6 вопросов в окне. Ошибся — можешь исправить, пойти дальше или вернуться к теории.', '🎯 Comprueba lo que has aprendido: 6 preguntas. Si fallas, puedes corregir, seguir o volver a la teoría.'),
          tr('🐱 Котёнок за рулём показывает на маршруте темы, где ты остановился, и проезжает вперёд, когда проходишь уроки.', '🐱 El gatito al volante marca en el recorrido dónde te quedaste y avanza cuando completas lecciones.'),
        ]),
    ('target', 'assets/ui/hero_roundabout.jpg', tr('Практика', 'Práctica'),
        tr('Три режима для повторения:', 'Tres modos para repasar:'),
        [
          tr('🧠 Умная тренировка — 15 вопросов. Чаще всего попадаются ошибки и вопросы, которые пора перепроверить.', '🧠 Práctica inteligente: 15 preguntas. Salen sobre todo tus fallos y las que toca volver a comprobar.'),
          tr('🗂️ По теме — выбери любую из 19 тем и получи 10 вопросов только по ней.', '🗂️ Por tema: elige cualquiera de los 19 temas y responde 10 preguntas solo de él.'),
          tr('🩹 Мои ошибки — только вопросы, на которых ты ошибся в последний раз.', '🩹 Mis fallos: solo las preguntas que fallaste la última vez.'),
          tr('📊 Мои результаты — точность по дням, рекорды, слабые темы и вопросы на перепроверке.', '📊 Tus resultados: acierto por día, récords, temas débiles y preguntas por confirmar.'),
        ]),
    ('trophy', 'assets/ui/hero_success.jpg', tr('Экзамен DGT', 'Examen DGT'),
        tr('Как настоящий экзамен на права категории B:', 'Como el examen real del permiso B:'),
        [
          tr('⏱️ 30 вопросов, 30 минут. Сдан, если ошибок не больше 3.', '⏱️ 30 preguntas en 30 minutos. Apruebas con 3 fallos como máximo.'),
          tr('🔢 Внизу номера вопросов: можно перейти к любому, отвеченные подсвечены.', '🔢 Abajo están los números: puedes saltar a cualquiera; las respondidas se marcan.'),
          tr('✔️ В конце «Проверить экзамен» — увидишь APTO/NO APTO и разбор каждого вопроса.', '✔️ Al final, «Corregir examen»: verás APTO/NO APTO y la explicación de cada pregunta.'),
        ]),
    ('chart', null, tr('Как считается вероятность сдачи', 'Cómo se calcula tu probabilidad de aprobar'),
        tr('Это честная оценка: какой шанс сделать не больше 3 ошибок на случайном экзамене из всего банка.', 'Es una estimación honesta: la probabilidad de cometer 3 fallos o menos en un examen al azar de todo el banco.'),
        [
          tr('🎚️ У каждого вопроса есть уровень знания от 0 до 5. Ошибка — уровень 0.', '🎚️ Cada pregunta tiene un nivel de 0 a 5. Si fallas, vuelve a 0.'),
          tr('🔁 Верный ответ в другой раз поднимает уровень на 1. Исправление сразу после разбора не считается — ты только что видел ответ.', '🔁 Acertarla otro día sube un nivel. Corregirla justo después de ver la explicación no cuenta.'),
          tr('🕵️ Если вопрос раньше заваливался, одного верного ответа мало: он вернётся на перепроверку через 1, 3, 7, 16 и 35 дней.', '🕵️ Si una pregunta la fallaste antes, un acierto no basta: volverá para comprobarla a los 1, 3, 7, 16 y 35 días.'),
          tr('📉 Давно не повторял (больше 2 недель) — уверенность постепенно снижается.', '📉 Si llevas más de 2 semanas sin repasarla, la confianza baja poco a poco.'),
          tr('🇪🇸 Считаются только ответы в условиях экзамена: на испанском и без подсказок. Мини-тесты в учебнике, вопросы с переводом на русский и с открытой подсказкой до ответа в прогноз не идут — на экзамене DGT их не будет.', '🇪🇸 Solo cuentan las respuestas en condiciones de examen: en español y sin ayuda. Los minitests del temario, las preguntas traducidas al ruso y las que abres con ayuda antes de responder no cuentan: en el examen DGT no tendrás nada de eso.'),
          tr('🌱 Неизученные темы считаются как ~45% — примерно угадывание. Поэтому в начале вероятность близка к нулю, и это правда.', '🌱 Los temas sin estudiar cuentan como ~45%, casi adivinar. Por eso al principio la probabilidad está cerca de cero: es lo realista.'),
        ]),
    ('flame', null, tr('Статистика', 'Estadísticas'),
        tr('На главной — твой путь, в практике — качество ответов:', 'En el inicio verás tu camino; en Práctica, la calidad de tus respuestas:'),
        [
          tr('🔥 Серия дней подряд, ⏰ время учёбы (считается только активное время), 📅 график активности за 14 дней.', '🔥 Días seguidos, ⏰ tiempo de estudio (solo el tiempo activo) y 📅 actividad de 14 días.'),
          tr('📚 Пройдено уроков, 🧠 сколько вопросов банка видел и ✅ сколько освоил (подтверждены повтором).', '📚 Lecciones completadas, 🧠 preguntas vistas y ✅ dominadas (confirmadas al repetirlas).'),
        ]),
    ('check', null, tr('Аккаунт и приватность', 'Cuenta y privacidad'),
        tr('Без пароля и без почты:', 'Sin contraseña y sin correo:'),
        [
          tr('🔑 Личный код — твой ключ. Сохрани его или отправь себе кнопкой «Поделиться»: по нему входишь с другого устройства.', '🔑 El código personal es tu llave: guárdalo o envíatelo con «Compartir» para entrar desde otro dispositivo.'),
          tr('🟦 Можно войти через Google — тогда код не нужен.', '🟦 También puedes entrar con Google y olvidarte del código.'),
          tr('🗑️ «Удалить мои данные» в настройках стирает всё с сервера и устройства. Мы храним только прогресс, без рекламы.', '🗑️ «Eliminar mis datos» en Ajustes lo borra todo del servidor y del dispositivo. Solo guardamos tu progreso, sin anuncios.'),
        ]),
  ];

  @override
  Widget build(BuildContext context) {
    final secs = _sections;
    return Scaffold(
      backgroundColor: _cream,
      body: Backdrop(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 200,
              backgroundColor: _night,
              foregroundColor: Colors.white,
              title: Text(tr('Как всё устроено', 'Cómo funciona'), style: const TextStyle(fontWeight: FontWeight.w800)),
              actions: const [HomeAction()],
              flexibleSpace: FlexibleSpaceBar(
                background: DecoratedBox(
                  decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF0F2A24), Color(0xFF16483C), Color(0xFF1D6B57)])),
                  child: SafeArea(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 56, 22, 18),
                          child: Row(children: [
                            stat3d('book', Icons.menu_book_rounded, size: 72),
                            const SizedBox(width: 14),
                            Expanded(
                              child: WordSafeText(tr('Руководство: учись умнее, а не дольше', 'Guía: estudia mejor, no más horas'),
                                  style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.15, letterSpacing: -.6)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 36),
                    child: Column(children: [
                      for (var i = 0; i < secs.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Stagger(index: i, child: _guideCard(secs[i])),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _guideCard((String, String?, String, String, List<String>) s) {
    final (icon, image, title, intro, points) = s;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: _ink.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (image != null) SizedBox(height: 150, child: Image.asset(image, fit: BoxFit.cover)),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              stat3d(icon, Icons.info_rounded, size: 42),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: const TextStyle(color: _ink, fontSize: 21, fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 8),
            Text(intro, style: TextStyle(color: _ink.withValues(alpha: .7), height: 1.45)),
            const SizedBox(height: 10),
            for (final p in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(p, style: const TextStyle(color: _ink, height: 1.5, fontSize: 15)),
              ),
          ]),
        ),
      ]),
    );
  }
}


/// Illustration made for this lesson (Codex); shows nothing until it exists.
class _LessonArt extends StatelessWidget {
  const _LessonArt({required this.lessonId});
  final String lessonId;
  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/ui/lessons/$lessonId.jpg',
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
      frameBuilder: (_, child, frame, _) => frame == null
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: ClipRRect(borderRadius: BorderRadius.circular(22), child: AspectRatio(aspectRatio: 4 / 3, child: FittedBox(fit: BoxFit.cover, child: child))),
            ),
    );
  }
}
