import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

void main() => runApp(const AutoescuelaApp());

const _ink = Color(0xFF18312D);
const _green = Color(0xFF1D6B57);
const _mint = Color(0xFFE7F3EE);
const _cream = Color(0xFFF8F5ED);
const _amber = Color(0xFFF2B84B);
const _permitBQuestionCount = 2866;

// Must match the `version:` line in pubspec.yaml — compared against GitHub release tags.
const _appVersion = '1.6.0';
const _updateRepo = 'SerkaFox/app_carne_de_conducir';

class AutoescuelaApp extends StatelessWidget {
  const AutoescuelaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Prava de Ispana',
      theme: ThemeData(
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
      home: const HomePage(),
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
  });

  factory QuestionProgress.fromJson(Map<String, dynamic> json) =>
      QuestionProgress(
        sessions: json['sessions'] as int? ?? 0,
        firstCorrect: json['firstCorrect'] as int? ?? 0,
        wrongAnswers: json['wrongAnswers'] as int? ?? 0,
        retryCorrections: json['retryCorrections'] as int? ?? 0,
      );

  int sessions;
  int firstCorrect;
  int wrongAnswers;
  int retryCorrections;

  double get difficulty => sessions == 0 ? 0 : wrongAnswers / sessions;

  Map<String, dynamic> toJson() => {
    'sessions': sessions,
    'firstCorrect': firstCorrect,
    'wrongAnswers': wrongAnswers,
    'retryCorrections': retryCorrections,
  };
}

class ProgressData {
  ProgressData({
    this.examsCompleted = 0,
    this.examsPassed = 0,
    this.questionsPresented = 0,
    this.questionsFirstCorrect = 0,
    this.retryCorrections = 0,
    this.wrongAnswers = 0,
    Map<String, QuestionProgress>? questions,
  }) : questions = questions ?? {};

  factory ProgressData.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'] as Map<String, dynamic>? ?? {};
    return ProgressData(
      examsCompleted: json['examsCompleted'] as int? ?? 0,
      examsPassed: json['examsPassed'] as int? ?? 0,
      questionsPresented: json['questionsPresented'] as int? ?? 0,
      questionsFirstCorrect: json['questionsFirstCorrect'] as int? ?? 0,
      retryCorrections: json['retryCorrections'] as int? ?? 0,
      wrongAnswers: json['wrongAnswers'] as int? ?? 0,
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
  final Map<String, QuestionProgress> questions;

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

  void recordFirstAnswer(String id, bool correct) {
    final item = questions.putIfAbsent(id, QuestionProgress.new);
    item.sessions++;
    questionsPresented++;
    if (correct) {
      item.firstCorrect++;
      questionsFirstCorrect++;
    } else {
      item.wrongAnswers++;
      wrongAnswers++;
    }
  }

  void recordRetryWrong(String id) {
    questions.putIfAbsent(id, QuestionProgress.new).wrongAnswers++;
    wrongAnswers++;
  }

  void recordRetryCorrect(String id) {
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
    try {
      final raw = await _channel.invokeMethod<String>('loadProgress');
      if (raw == null || raw.isEmpty) return ProgressData();
      return ProgressData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on PlatformException {
      return ProgressData();
    }
  }

  Future<void> saveProgress(ProgressData progress) async {
    await _channel.invokeMethod<void>('saveProgress', {
      'json': jsonEncode(progress.toJson()),
    });
  }

  Future<String> translate(String text) async {
    return await _channel.invokeMethod<String>('translate', {'text': text}) ??
        text;
  }

  Future<String> loadStudentName() async {
    try {
      return await _channel.invokeMethod<String>('loadStudentName') ?? '';
    } on PlatformException {
      return '';
    }
  }

  Future<void> saveStudentName(String name) async {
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
  });
  factory TextbookSection.fromJson(Map<String, dynamic> json) =>
      TextbookSection(
        id: json['sectionId'] as String,
        titleRu: json['titleRu'] as String,
        titleEs: json['titleEs'] as String,
        descriptionRu: json['descriptionRu'] as String,
      );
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
  );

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
  bool get isFuture => status == 'future';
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
  });
  factory ModernSign.fromJson(Map<String, dynamic> json) => ModernSign(
    code: json['code'] as String,
    nameEs: json['nameEs'] as String,
    meaningRu: json['meaningRu'] as String,
  );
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
  final raw = await Future.wait([
    rootBundle.loadString('assets/data/questions_b_current.json'),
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
    futureQuestions: parseList(raw[1], Question.fromJson),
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
  while (result.length < count && pool.isNotEmpty) {
    final weights = pool
        .map((question) {
          final item = progress.questions[question.id];
          if (item == null || item.sessions == 0) return 2.4;
          return 1.0 + item.difficulty * 7.0 + min(item.wrongAnswers, 6) * .65;
        })
        .toList(growable: false);
    final total = weights.fold<double>(0, (sum, weight) => sum + weight);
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
    _checkForUpdate();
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
          ),
        ),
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
        actions: [
          IconButton(
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_rounded, color: _ink),
            tooltip: 'Настройки',
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<ProgressData>(
          future: _progress,
          builder: (context, snapshot) {
            final progress = snapshot.data ?? ProgressData();
            return ListView(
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
                    final displayName = (name == null || name.isEmpty)
                        ? 'Tanya'
                        : name;
                    return Text(
                      '$displayName en coche',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 39,
                        letterSpacing: -1.2,
                      ),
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
                  child: Image.asset(
                    'assets/tanyakoche_icon.png',
                    width: 230,
                    height: 230,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 16),
                _PredictionCard(progress: progress),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        value:
                            '${progress.examsPassed}/${progress.examsCompleted}',
                        label: 'экзаменов\nсдано',
                        icon: Icons.verified_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        value: '${(progress.firstTryAccuracy * 100).round()}%',
                        label: 'верно с\nпервой попытки',
                        icon: Icons.bolt_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        value: '${progress.retryCorrections}',
                        label: 'исправлено\nпосле разбора',
                        icon: Icons.school_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _starting ? null : _openTextbook,
                  icon: const Icon(Icons.menu_book_rounded),
                  label: const Text(
                    'Учебник · 108 уроков',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _amber,
                    foregroundColor: _ink,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _starting ? null : () => _start(exam: true),
                  icon: const Icon(Icons.assignment_turned_in_rounded),
                  label: const Text(
                    'Экзамен · 30 вопросов',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _starting ? null : () => _start(exam: false),
                  icon: const Icon(Icons.psychology_rounded),
                  label: const Text(
                    'Умная тренировка · 15 вопросов',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _green,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    side: const BorderSide(color: _green, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
                if (_starting) ...[
                  const SizedBox(height: 14),
                  const Center(child: CircularProgressIndicator()),
                ],
                const SizedBox(height: 16),
                Text(
                  'Permiso B · $_permitBQuestionCount актуальных вопросов · без рекламы',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _ink.withValues(alpha: .55)),
                ),
              ],
            );
          },
        ),
      ),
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
                const Text(
                  'Прогноз сдачи',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  progress.hasPredictionData
                      ? 'Оценка по ответам с первой попытки и истории экзаменов.'
                      : 'Пройди первую тренировку — появится персональная оценка.',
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
    ).showSnackBar(const SnackBar(content: Text('Сохранено')));
  }

  Future<void> _confirmResetStatistics() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Сбросить статистику?'),
        content: const Text(
          'Весь прогресс по вопросам, счётчики экзаменов и правильных ответов будут удалены безвозвратно.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Сбросить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.bridge.saveProgress(ProgressData());
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Статистика сброшена')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Имя обучающегося',
                  style: TextStyle(fontWeight: FontWeight.w800, color: _ink),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: 'Введите имя',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  textCapitalization: TextCapitalization.words,
                  onSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _save, child: const Text('Сохранить')),
                const Divider(height: 40),
                const Text(
                  'Статистика',
                  style: TextStyle(fontWeight: FontWeight.w800, color: _ink),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _confirmResetStatistics,
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                  icon: const Icon(Icons.delete_forever_rounded),
                  label: const Text('Сбросить статистику'),
                ),
                const SizedBox(height: 24),
                Text(
                  'Версия приложения: $_appVersion',
                  style: TextStyle(color: _ink.withValues(alpha: .55)),
                ),
              ],
            ),
    );
  }
}

class TextbookPage extends StatelessWidget {
  const TextbookPage({super.key, required this.data, required this.progress});
  final StudyData data;
  final ProgressData progress;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Учебник permiso B')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _green,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Учусь → закрепляю → сдаю',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  '108 коротких уроков на русском, примеры, ловушки экзамена и практика по каждой теме.',
                  style: TextStyle(color: Colors.white, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GlossaryPage(terms: data.glossary),
                    ),
                  ),
                  icon: const Icon(Icons.translate_rounded),
                  label: const Text('Словарь ES–RU'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ModernSignsPage(signs: data.modernSigns),
                    ),
                  ),
                  icon: const Icon(Icons.traffic_rounded),
                  label: const Text('Знаки 2025'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          for (final section in data.sections)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SectionLessonsPage(
                        data: data,
                        section: section,
                        progress: progress,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Row(
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: section.id.startsWith('19_')
                                ? const Color(0xFFFFF3D5)
                                : _mint,
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: SvgPicture.asset(
                            'assets/textbook/sections/${section.id}.svg',
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                section.titleRu,
                                style: const TextStyle(
                                  color: _ink,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                section.descriptionRu,
                                style: TextStyle(
                                  color: _ink.withValues(alpha: .62),
                                  height: 1.25,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: _green),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SectionLessonsPage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final lessons = data.lessons
        .where((lesson) => lesson.sectionId == section.id)
        .toList(growable: false);
    return Scaffold(
      appBar: AppBar(title: Text(section.titleRu)),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
        itemCount: lessons.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final lesson = lessons[index];
          return Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(19),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.all(15),
              leading: CircleAvatar(
                backgroundColor: lesson.isFuture
                    ? const Color(0xFFFFF3D5)
                    : _mint,
                foregroundColor: _green,
                child: Text('${index + 1}'),
              ),
              title: Text(
                lesson.titleRu,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w900,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  lesson.isFuture
                      ? 'Вступает ${lesson.effectiveFrom ?? '01.10.2026'}'
                      : lesson.titleEs,
                  style: TextStyle(
                    color: lesson.isFuture ? const Color(0xFF9A6500) : _green,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LessonPage(
                    data: data,
                    lesson: lesson,
                    progress: progress,
                  ),
                ),
              ),
            ),
          );
        },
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

  Future<void> _practice(BuildContext context) async {
    final byId = data.questionsById;
    final questions = lesson.practiceQuestionIds
        .map((id) => byId[id])
        .whereType<Question>()
        .take(10)
        .toList(growable: false);
    if (questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Для этого урока практика ещё готовится.'),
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
          studyData: data,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sourcesById = {for (final source in data.sources) source.key: source};
    return Scaffold(
      appBar: AppBar(title: Text(lesson.titleRu)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          if (lesson.isFuture)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3D5),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'Вступает ${lesson.effectiveFrom ?? '01.10.2026'}. Изучай заранее, но до этой даты правило не смешивается с обычным экзаменом.',
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
            ),
          if (lesson.isFuture) const SizedBox(height: 12),
          if (lesson.diagram != null)
            Container(
              height: 220,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: SvgPicture.asset(
                'assets/textbook/diagrams/${lesson.diagram}',
              ),
            )
          else if (lesson.sourceImageExamples.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.asset(
                'assets/${lesson.sourceImageExamples.first}',
                height: 220,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            lesson.titleRu,
            style: const TextStyle(
              color: _ink,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            lesson.titleEs,
            style: const TextStyle(
              color: _green,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          _LessonBlock(
            title: 'Правило простыми словами',
            children: lesson.theoryRu,
            color: Colors.white,
          ),
          if (lesson.storyRu.isNotEmpty) ...[
            const SizedBox(height: 10),
            _LessonBlock(
              title: 'Представь ситуацию',
              children: [lesson.storyRu],
              color: _mint,
            ),
          ],
          if (lesson.examTrapsRu.isNotEmpty) ...[
            const SizedBox(height: 10),
            _LessonBlock(
              title: 'Ловушки экзамена',
              children: lesson.examTrapsRu,
              color: const Color(0xFFFFE8E4),
            ),
          ],
          if (lesson.memoryTipRu.isNotEmpty) ...[
            const SizedBox(height: 10),
            _LessonBlock(
              title: 'Как запомнить',
              children: [lesson.memoryTipRu],
              color: const Color(0xFFFFF3D5),
            ),
          ],
          if (lesson.keyTermsEsRu.isNotEmpty) ...[
            const SizedBox(height: 10),
            _LessonBlock(
              title: 'Термины ES → RU',
              children: lesson.keyTermsEsRu
                  .map((term) => '${term.es} — ${term.ru}')
                  .toList(growable: false),
              color: Colors.white,
            ),
          ],
          if (lesson.sourceRefs.isNotEmpty) ...[
            const SizedBox(height: 10),
            _LessonBlock(
              title: 'Источники',
              children: lesson.sourceRefs
                  .map((key) {
                    final source = sourcesById[key];
                    if (source == null) return key;
                    return source.url == null
                        ? source.title
                        : '${source.title}\n${source.url}';
                  })
                  .toList(growable: false),
              color: Colors.white,
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _practice(context),
            icon: const Icon(Icons.psychology_rounded),
            label: const Text(
              'Закрепить урок вопросами',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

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
    return Container(
      padding: const EdgeInsets.all(17),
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
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          for (final item in children)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                children.length == 1 ? item : '• $item',
                style: const TextStyle(color: _ink, height: 1.45),
              ),
            ),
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
      appBar: AppBar(title: const Text('Новые знаки 2025')),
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
                        sign.meaningRu,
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

class ExamPage extends StatefulWidget {
  const ExamPage({
    super.key,
    required this.questions,
    required this.progress,
    required this.isExam,
    required this.studyData,
  });
  final List<Question> questions;
  final ProgressData progress;
  final bool isExam;
  final StudyData studyData;

  @override
  State<ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<ExamPage> {
  final _bridge = AppBridge();
  int _index = 0;
  int? _selected;
  bool _checked = false;
  bool _translating = false;
  bool _isRetry = false;
  int _firstAttemptCorrect = 0;
  int _correctedAfterRetry = 0;
  TranslationBlock? _translation;

  Question get _question => widget.questions[_index];
  bool get _isCorrect => _selected == _question.correctIndex;

  Future<TranslationBlock?> _ensureTranslation() async {
    if (_translation != null) return _translation;
    // Translations are baked into the question data (questionRu/answersRu/
    // explanationRu), so this is instant and needs no platform call.
    final hasAnswersRu =
        _question.answersRu.length == _question.answers.length;
    final explanationEs = _question.explanation?.trim();
    String? explanationRu;
    if (explanationEs?.isNotEmpty == true) {
      explanationRu = _question.explanationRu?.trim().isNotEmpty == true
          ? _question.explanationRu
          : (_question.teacherExplanationRu?.trim().isNotEmpty == true
                ? _question.teacherExplanationRu
                : explanationEs);
    }
    final translated = TranslationBlock(
      question: _question.questionRu?.trim().isNotEmpty == true
          ? _question.questionRu!
          : _question.question,
      answers: hasAnswersRu ? _question.answersRu : _question.answers,
      explanation: explanationRu,
    );
    if (mounted) setState(() => _translation = translated);
    return translated;
  }

  Future<void> _toggleTranslation() async {
    if (_translation != null) {
      setState(() => _translation = null);
    } else {
      await _ensureTranslation();
    }
  }

  Future<void> _showTeacher({int? wrongAnswer}) async {
    final translated = await _ensureTranslation();
    if (!mounted) return;
    var openLesson = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cream,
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

  Future<void> _check() async {
    if (_selected == null || _checked) return;
    final selected = _selected!;
    final correct = _isCorrect;
    setState(() {
      _checked = true;
      if (!_isRetry && correct) _firstAttemptCorrect++;
      if (_isRetry && correct) _correctedAfterRetry++;
    });

    if (_isRetry) {
      if (correct) {
        widget.progress.recordRetryCorrect(_question.id);
      } else {
        widget.progress.recordRetryWrong(_question.id);
      }
    } else {
      widget.progress.recordFirstAnswer(_question.id, correct);
    }
    await _bridge.saveProgress(widget.progress);
    if (!correct && mounted) await _showTeacher(wrongAnswer: selected);
  }

  Future<void> _continue() async {
    if (!_isCorrect) {
      setState(() {
        _isRetry = true;
        _selected = null;
        _checked = false;
      });
      return;
    }
    if (_index < widget.questions.length - 1) {
      setState(() {
        _index++;
        _selected = null;
        _checked = false;
        _isRetry = false;
        _translation = null;
      });
      return;
    }

    final errors = widget.questions.length - _firstAttemptCorrect;
    final passed = widget.isExam && errors <= 3;
    if (widget.isExam) {
      widget.progress.recordExam(passed);
      await _bridge.saveProgress(widget.progress);
    }
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ResultPage(
          firstAttemptCorrect: _firstAttemptCorrect,
          correctedAfterRetry: _correctedAfterRetry,
          total: widget.questions.length,
          isExam: widget.isExam,
          passed: passed,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayQuestion = _translation?.question ?? _question.question;
    final displayAnswers = _translation?.answers ?? _question.answers;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.isExam ? 'Экзамен' : 'Тренировка'} · ${_index + 1}/${widget.questions.length}',
        ),
        actions: [
          IconButton(
            tooltip: 'Объяснить правило',
            onPressed: _translating ? null : _showTeacher,
            icon: const Icon(Icons.help_rounded),
          ),
          IconButton(
            tooltip: _translation == null ? 'Перевести' : 'Оригинал',
            onPressed: _translating ? null : _toggleTranslation,
            icon: _translating
                ? const SizedBox.square(
                    dimension: 21,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    _translation == null
                        ? Icons.translate_rounded
                        : Icons.language_rounded,
                  ),
          ),
        ],
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: (_index + 1) / widget.questions.length,
            minHeight: 5,
            backgroundColor: _mint,
            color: _green,
          ),
          if (_isRetry)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              color: const Color(0xFFFFF3D5),
              child: const Text(
                'Повтори правило и ответь ещё раз — этот вопрос нужно закрепить.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _ink, fontWeight: FontWeight.w800),
              ),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
              children: [
                if (_question.image != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      'assets/${_question.image}',
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        displayQuestion,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: _amber,
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Учитель объяснит правило',
                        onPressed: _translating ? null : _showTeacher,
                        icon: const Icon(
                          Icons.question_mark_rounded,
                          color: _ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                for (
                  var answerIndex = 0;
                  answerIndex < displayAnswers.length;
                  answerIndex++
                )
                  AnswerTile(
                    label: String.fromCharCode(65 + answerIndex),
                    text: displayAnswers[answerIndex],
                    selected: _selected == answerIndex,
                    checked: _checked,
                    correct: _question.correctIndex == answerIndex,
                    onTap: _checked
                        ? null
                        : () => setState(() => _selected = answerIndex),
                  ),
                if (_checked) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _isCorrect
                          ? const Color(0xFFE3F4EA)
                          : const Color(0xFFFFE8E4),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _isCorrect
                              ? Icons.check_circle_rounded
                              : Icons.school_rounded,
                          color: _isCorrect
                              ? const Color(0xFF168455)
                              : const Color(0xFFB83D32),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _isCorrect
                                ? (_isRetry
                                      ? 'Теперь правильно — правило закреплено.'
                                      : 'Верно с первой попытки!')
                                : 'Ответ неверный. Прочитай разбор учителя и попробуй снова.',
                            style: const TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _checked
                      ? _continue
                      : (_selected == null ? null : _check),
                  child: Text(
                    !_checked
                        ? 'Проверить ответ'
                        : (!_isCorrect
                              ? 'Повторить этот вопрос'
                              : (_index == widget.questions.length - 1
                                    ? 'Показать результат'
                                    : 'Следующий вопрос')),
                    style: const TextStyle(fontWeight: FontWeight.w900),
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
        question.teacherExplanationRu ??
        translation?.explanation ??
        question.explanation?.trim();
    final editorial = editorialNoteFor(question);
    final wrongLabel = wrongAnswer == null
        ? null
        : String.fromCharCode(65 + wrongAnswer!);
    String? specificWrongReason;
    if (wrongLabel != null) {
      for (final item in question.whyOtherAnswersWrongRu) {
        if (item.label == wrongLabel) {
          specificWrongReason = item.reason;
          break;
        }
      }
    }
    final reasoning = question.reasoningStepsRu.isNotEmpty
        ? question.reasoningStepsRu
        : const [
            'Прочитай вопрос до конца и выдели ключевое условие.',
            'Определи применимое правило, а не ориентируйся на знакомые слова.',
            'Сравни каждый вариант с условием и исключи противоречащие ему.',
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
              const Row(
                children: [
                  Icon(Icons.school_rounded, color: _green, size: 30),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Разбор преподавателя',
                      style: TextStyle(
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
                title: 'Какой ответ правильный',
                body: correct,
                color: const Color(0xFFE3F4EA),
              ),
              if (wrongAnswer != null && wrongAnswer! < answers.length) ...[
                const SizedBox(height: 10),
                _TeacherBlock(
                  title: 'Почему твой ответ не подходит',
                  body: specificWrongReason?.isNotEmpty == true
                      ? specificWrongReason!
                      : 'Вариант «${answers[wrongAnswer!]}» противоречит условию или правилу ниже. '
                            'Не запоминай только букву ответа: найди ключевое условие и примени правило.',
                  color: const Color(0xFFFFE8E4),
                ),
              ],
              const SizedBox(height: 10),
              _TeacherBlock(
                title: 'Почему именно так',
                body: explanation?.isNotEmpty == true
                    ? explanation!
                    : 'Для этого вопроса в исходной базе нет отдельного комментария. '
                          'Запомни смысл правильного варианта: «$correct». '
                          'При повторе сначала выдели, о каком участнике движения, знаке или условии спрашивают, '
                          'и только потом сравни варианты.',
                color: Colors.white,
              ),
              const SizedBox(height: 10),
              _TeacherBlock(
                title: 'Как рассуждать на экзамене',
                body: [
                  for (var index = 0; index < reasoning.length; index++)
                    '${index + 1}. ${reasoning[index]}',
                ].join('\n'),
                color: const Color(0xFFFFF3D5),
              ),
              if (question.memoryTipRu?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 10),
                _TeacherBlock(
                  title: 'Как запомнить',
                  body: question.memoryTipRu!,
                  color: _mint,
                ),
              ],
              if (question.keyTermsEsRu.isNotEmpty) ...[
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
                  title: 'Нужна дополнительная проверка',
                  body:
                      question.reviewNoteRu ??
                      'Формулировка зависит от меняющихся норм или статистики.',
                  color: const Color(0xFFFFE8E4),
                ),
              ],
              if (editorial != null) ...[
                const SizedBox(height: 10),
                _TeacherBlock(
                  title: editorial.title,
                  body:
                      '${editorial.body}\nИсточник: ${editorial.source ?? 'DGT'}',
                  color: const Color(0xFFFFF3D5),
                ),
              ],
              const SizedBox(height: 16),
              if (onOpenLesson != null) ...[
                OutlinedButton.icon(
                  onPressed: onOpenLesson,
                  icon: const Icon(Icons.menu_book_rounded),
                  label: const Text(
                    'Открыть урок по этому правилу',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  wrongAnswer == null
                      ? 'Понятно, вернуться к вопросу'
                      : 'Понятно, попробую ещё раз',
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
    return const EditorialNote(
      title: 'Актуализация правила V-16',
      body:
          'С 1 января 2026 года в Испании применяется подключённый маяк V-16, '
          'сертифицированный DGT. Вопросы о переходном периоде и выборе между '
          'маяком и треугольниками нужно считать историческими.',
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
                    ? (passed ? 'Экзамен сдан' : 'Пока не сдан')
                    : 'Тренировка завершена',
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w900,
                  fontSize: 36,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '$firstAttemptCorrect из $total верно с первой попытки. '
                'Ошибок: $errors. После разбора исправлено: $correctedAfterRetry.',
                style: TextStyle(
                  color: _ink.withValues(alpha: .7),
                  fontSize: 18,
                  height: 1.45,
                ),
              ),
              if (isExam && !passed) ...[
                const SizedBox(height: 14),
                const Text(
                  'Сложные вопросы получили повышенный приоритет и будут чаще встречаться в следующих тренировках.',
                  style: TextStyle(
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
                  label: const Text(
                    'На главный экран',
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
