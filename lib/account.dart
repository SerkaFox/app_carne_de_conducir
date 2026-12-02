// Accounts for the web version: personal code or Google, progress synced to
// /api on coche.listoya.es. On Android the app keeps working fully offline.
part of 'main.dart';

class Account {
  Account._();
  static final instance = Account._();

  String? token;
  String? personalCode;
  String method = '';
  String email = '';
  bool guest = false;

  bool get signedIn => token != null;
  bool get needsLogin => kIsWeb && !signedIn && !guest;

  static Map<String, String> _headers(String? token) => {
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('session');
    personalCode = prefs.getString('personalCode');
    method = prefs.getString('accountMethod') ?? '';
    email = prefs.getString('accountEmail') ?? '';
    guest = prefs.getBool('guest') ?? false;
    if (!kIsWeb) return;
    // Google sign-in comes back as /#token=... (or /#login_error=google).
    final fragment = Uri.base.fragment;
    if (fragment.startsWith('token=')) {
      await _setSession(fragment.substring(6));
      await syncAfterLogin();
    }
  }

  Future<void> _setSession(String value) async {
    token = value;
    guest = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('session', value);
    await prefs.remove('guest');
  }

  Future<bool> googleAvailable() async {
    try {
      final r = await http.get(Uri.parse('/api/config'));
      return r.statusCode == 200 && (jsonDecode(r.body)['google'] == true);
    } catch (_) {
      return false;
    }
  }

  /// Creates a new profile and returns its personal code.
  Future<String?> createCode() async {
    final r = await http.post(
      Uri.parse('/api/code/new'),
      headers: _headers(null),
      body: jsonEncode({'lang': appLang.value}),
    );
    if (r.statusCode != 200) return null;
    final d = jsonDecode(r.body) as Map<String, dynamic>;
    await _setSession(d['token'] as String);
    personalCode = d['code'] as String;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('personalCode', personalCode!);
    await syncAfterLogin();
    return personalCode;
  }

  /// Returns null on success, or an error message.
  Future<String?> loginWithCode(String code) async {
    final r = await http.post(
      Uri.parse('/api/code/login'),
      headers: _headers(null),
      body: jsonEncode({'code': code}),
    );
    if (r.statusCode == 404) return tr('Код не найден.', 'Código no encontrado.');
    if (r.statusCode == 429) {
      return tr('Слишком много попыток, подождите.', 'Demasiados intentos, espera un poco.');
    }
    if (r.statusCode != 200) return tr('Ошибка соединения.', 'Error de conexión.');
    await _setSession((jsonDecode(r.body) as Map<String, dynamic>)['token'] as String);
    personalCode = code.toUpperCase();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('personalCode', personalCode!);
    await syncAfterLogin();
    return null;
  }

  Future<void> continueAsGuest() async {
    guest = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('guest', true);
  }

  /// After login: take the server profile, or upload this device's data if
  /// the profile is still empty.
  Future<void> syncAfterLogin() async {
    final me = await fetchMe();
    if (me == null) return;
    final prefs = await SharedPreferences.getInstance();
    method = me['method'] as String? ?? '';
    email = me['email'] as String? ?? '';
    await prefs.setString('accountMethod', method);
    await prefs.setString('accountEmail', email);
    final serverProgress = me['progress'];
    if (serverProgress != null) {
      await prefs.setString('progress', jsonEncode(serverProgress));
      await prefs.setString('studentName', me['name'] as String? ?? '');
      final lang = me['lang'] as String? ?? '';
      if (lang == 'es' || lang == 'ru') await setAppLang(lang);
    } else {
      final local = prefs.getString('progress');
      await push({
        if (local != null) 'progress': jsonDecode(local),
        'name': prefs.getString('studentName') ?? '',
        'lang': appLang.value,
      });
    }
  }

  Future<Map<String, dynamic>?> fetchMe() async {
    if (token == null) return null;
    try {
      final r = await http.get(Uri.parse('/api/me'), headers: _headers(token));
      if (r.statusCode == 401) {
        await _forget();
        return null;
      }
      return r.statusCode == 200 ? jsonDecode(r.body) as Map<String, dynamic> : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> push(Map<String, dynamic> fields) async {
    if (token == null) return;
    try {
      await http.put(Uri.parse('/api/me'), headers: _headers(token), body: jsonEncode(fields));
    } catch (_) {
      // offline: local copy is kept, next save retries
    }
  }

  Future<void> logout() async {
    if (token != null) {
      try {
        await http.post(Uri.parse('/api/logout'), headers: _headers(token));
      } catch (_) {}
    }
    await _forget(clearData: true);
  }

  /// Deletes the profile on the server and everything on this device.
  Future<bool> deleteEverything() async {
    if (token != null) {
      final r = await http.delete(Uri.parse('/api/me'), headers: _headers(token));
      if (r.statusCode != 200 && r.statusCode != 401) return false;
    }
    await _forget(clearData: true);
    return true;
  }

  Future<void> _forget({bool clearData = false}) async {
    token = null;
    personalCode = null;
    method = '';
    email = '';
    guest = false;
    final prefs = await SharedPreferences.getInstance();
    for (final k in ['session', 'personalCode', 'accountMethod', 'accountEmail', 'guest']) {
      await prefs.remove(k);
    }
    if (clearData) {
      for (final k in ['progress', 'studentName']) {
        await prefs.remove(k);
      }
    }
  }
}

/// Decides between the sign-in page and the app.
class RootGate extends StatefulWidget {
  const RootGate({super.key});
  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  @override
  Widget build(BuildContext context) {
    if (Account.instance.needsLogin) {
      return LoginPage(onDone: () => setState(() {}));
    }
    return const HomePage();
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _Slide {
  const _Slide(this.image, this.titleEs, this.titleRu, this.textEs, this.textRu);
  final String image, titleEs, titleRu, textEs, textRu;
}

const _slides = [
  _Slide('assets/ui/hero_road.jpg', 'Aprende', 'Учись',
      '116 lecciones claras con la reforma de 2026.', '116 понятных уроков с реформой 2026 года.'),
  _Slide('assets/ui/hero_city.jpg', 'Entiende', 'Понимай',
      'Cada fallo viene con la explicación del profesor.', 'Каждая ошибка — с разбором преподавателя.'),
  _Slide('assets/ui/hero_roundabout.jpg', 'Practica', 'Тренируйся',
      'Exámenes de 30 preguntas en 30 minutos, como en la DGT.', 'Экзамены: 30 вопросов за 30 минут, как в DGT.'),
  _Slide('assets/ui/hero_success.jpg', 'Aprueba', 'Сдавай',
      'Tu probabilidad de aprobar, calculada con tus respuestas.', 'Прогноз сдачи по твоим собственным ответам.'),
];

class _LoginPageState extends State<LoginPage> with TickerProviderStateMixin {
  late final AnimationController _kenBurns = AnimationController(vsync: this, duration: const Duration(seconds: 7))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => _slide = (_slide + 1) % _slides.length);
        _kenBurns.forward(from: 0);
      }
    })
    ..forward();
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  int _slide = 0;
  final _codeCtrl = TextEditingController();
  bool _busy = false;
  bool _google = false;
  bool _haveCode = false;
  String? _error;
  String? _newCode;

  @override
  void initState() {
    super.initState();
    Account.instance.googleAvailable().then((v) {
      if (mounted) setState(() => _google = v);
    });
    if (Uri.base.fragment.startsWith('login_error')) {
      _error = tr('Не удалось войти через Google.', 'No se pudo entrar con Google.');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final s in _slides) {
      precacheImage(AssetImage(s.image), context);
    }
  }

  @override
  void dispose() {
    _kenBurns.dispose();
    _intro.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (_) {
      _error = tr('Ошибка соединения. Попробуйте ещё раз.', 'Error de conexión. Inténtalo de nuevo.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _createCode() => _run(() async {
    final code = await Account.instance.createCode();
    if (code == null) throw StateError('no code');
    _newCode = code;
  });

  Future<void> _login() => _run(() async {
    final err = await Account.instance.loginWithCode(_codeCtrl.text.trim());
    if (err != null) {
      _error = err;
    } else {
      widget.onDone();
    }
  });

  // ---------- visuals ----------

  Widget _carousel({required bool tall}) {
    final s = _slides[_slide];
    return AnimatedBuilder(
      animation: _kenBurns,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_kenBurns.value);
        final dir = _slide.isEven ? 1.0 : -1.0;
        return Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 1100),
              switchInCurve: Curves.easeOut,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: Transform.scale(
                key: ValueKey(_slide),
                scale: 1.04 + .08 * t,
                alignment: Alignment(dir * (.2 - .4 * t), -.1),
                child: Image.asset(s.image, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
              ),
            ),
            // soft gradient for legible captions
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x00000000), Color(0xAA0E2A23)],
                  stops: [0, .5, 1],
                ),
              ),
            ),
            Positioned(
              left: tall ? 40 : 22,
              right: tall ? 40 : 22,
              bottom: tall ? 44 : 20,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 600),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, .25), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
                child: Column(
                  key: ValueKey(_slide),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isEs ? s.titleEs : s.titleRu,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: tall ? 54 : 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isEs ? s.textEs : s.textRu,
                      style: TextStyle(color: Colors.white.withValues(alpha: .9), fontSize: tall ? 19 : 15, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        for (var i = 0; i < _slides.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 400),
                            margin: const EdgeInsets.only(right: 6),
                            height: 6,
                            width: i == _slide ? 28 : 6,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: i == _slide ? 1 : .5),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _brand() => Row(
    children: [
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: _amber, width: 2)),
        child: ClipOval(child: Image.asset('assets/tanyakoche_icon.png', fit: BoxFit.cover)),
      ),
      const SizedBox(width: 10),
      const Expanded(
        child: Text('Teórico DGT', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      _LangPill(),
    ],
  );

  Widget _form() {
    final fade = CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, .06), end: Offset.zero).animate(fade),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('Твой путь\nк правам B', 'Tu camino\nal permiso B'),
              style: const TextStyle(color: _ink, fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -1.6, height: 1.05),
            ),
            const SizedBox(height: 14),
            Text(
              tr(
                'Войди, чтобы приложение помнило твои экзамены, ошибки и прогноз сдачи — на телефоне и на компьютере. '
                    'Без пароля и без почты. Удалить всё можно одной кнопкой.',
                'Entra para que la app recuerde tus exámenes, tus fallos y tu probabilidad de aprobar, en el móvil y en el ordenador. '
                    'Sin contraseña y sin correo. Puedes borrarlo todo con un botón.',
              ),
              style: TextStyle(color: _ink.withValues(alpha: .66), height: 1.5, fontSize: 15.5, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 26),
            if (_newCode != null) ..._codeCreated() else ..._options(),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Color(0xFFB83D32), fontWeight: FontWeight.w700)),
            ],
            if (_busy) ...[
              const SizedBox(height: 14),
              const Center(child: SizedBox.square(dimension: 26, child: CircularProgressIndicator(strokeWidth: 3))),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                Icon(Icons.lock_outline_rounded, size: 16, color: _ink.withValues(alpha: .45)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tr('Храним только прогресс. Без рекламы и без передачи данных третьим лицам.',
                        'Solo guardamos tu progreso. Sin anuncios y sin ceder datos a terceros.'),
                    style: TextStyle(color: _ink.withValues(alpha: .5), fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  ButtonStyle get _big => FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(56),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
  );

  List<Widget> _options() => [
    if (_google) ...[
      OutlinedButton.icon(
        onPressed: _busy ? null : () => launchSameTab('/api/google/start'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          backgroundColor: Colors.white,
          foregroundColor: _ink,
          side: const BorderSide(color: Color(0xFFDDE3DF)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        icon: const Text('G', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: Color(0xFF4285F4))),
        label: Text(tr('Войти через Google', 'Continuar con Google')),
      ),
      const SizedBox(height: 10),
    ],
    FilledButton.icon(
      onPressed: _busy ? null : _createCode,
      style: _big,
      icon: const Icon(Icons.key_rounded),
      label: Text(tr('Создать мой личный код', 'Crear mi código personal')),
    ),
    const SizedBox(height: 10),
    AnimatedSize(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: !_haveCode
          ? OutlinedButton(
              onPressed: _busy ? null : () => setState(() => _haveCode = true),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                foregroundColor: _green,
                side: const BorderSide(color: _green, width: 1.4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              child: Text(tr('У меня уже есть код', 'Ya tengo un código')),
            )
          : Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeCtrl,
                    autofocus: true,
                    textCapitalization: TextCapitalization.characters,
                    onSubmitted: (_) => _login(),
                    style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 18),
                    decoration: InputDecoration(
                      hintText: 'K7Q-29XB-M4',
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFDDE3DF))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFDDE3DF))),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    onPressed: _busy ? null : _login,
                    style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    child: const Icon(Icons.arrow_forward_rounded),
                  ),
                ),
              ],
            ),
    ),
    const SizedBox(height: 8),
    TextButton(
      onPressed: _busy
          ? null
          : () async {
              await Account.instance.continueAsGuest();
              widget.onDone();
            },
      child: Text(
        tr('Продолжить без входа — только на этом устройстве', 'Seguir sin cuenta — solo en este dispositivo'),
        textAlign: TextAlign.center,
        style: TextStyle(color: _ink.withValues(alpha: .55), fontWeight: FontWeight.w700),
      ),
    ),
  ];

  List<Widget> _codeCreated() => [
    TweenAnimationBuilder<double>(
      tween: Tween(begin: .85, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1D6B57), Color(0xFF2A8A70)]),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: _green.withValues(alpha: .3), blurRadius: 30, offset: const Offset(0, 12))],
        ),
        child: Column(
          children: [
            Text(tr('Твой личный код', 'Tu código personal'),
                style: TextStyle(color: Colors.white.withValues(alpha: .85), fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SelectableText(
              _newCode!,
              style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800, letterSpacing: 3),
            ),
            const SizedBox(height: 10),
            Text(
              tr('Сохрани его (скриншот или заметка) — по нему ты войдёшь с другого устройства. Восстановить код нельзя.',
                  'Guárdalo (captura o nota): con él entrarás desde otro dispositivo. No se puede recuperar.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: .85), height: 1.45),
            ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 12),
    OutlinedButton.icon(
      onPressed: () {
        Clipboard.setData(ClipboardData(text: _newCode!));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Код скопирован', 'Código copiado'))));
      },
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      icon: const Icon(Icons.copy_rounded),
      label: Text(tr('Скопировать', 'Copiar')),
    ),
    const SizedBox(height: 10),
    FilledButton(onPressed: widget.onDone, style: _big, child: Text(tr('Сохранил, поехали!', '¡Guardado, vamos!'))),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            Expanded(flex: 11, child: ClipRect(child: _carousel(tall: true))),
            Expanded(
              flex: 9,
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 32),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [_brand(), const SizedBox(height: 48), _form()],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: [
            _brand(),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: SizedBox(height: 300, child: _carousel(tall: false)),
            ),
            const SizedBox(height: 26),
            _form(),
          ],
        ),
      ),
    );
  }
}

class _LangPill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    Widget item(String code, String label) {
      final on = appLang.value == code;
      return GestureDetector(
        onTap: () => setAppLang(code),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: on ? _ink : Colors.transparent, borderRadius: BorderRadius.circular(20)),
          child: Text(label, style: TextStyle(color: on ? Colors.white : _ink, fontWeight: FontWeight.w800, fontSize: 13)),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFDDE3DF))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [item('es', 'ES'), item('ru', 'RU')]),
    );
  }
}

/// Light driving-themed backdrop behind app pages.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: _cream,
      image: DecorationImage(
        image: AssetImage('assets/ui/backdrop.jpg'),
        fit: BoxFit.cover,
        opacity: .9,
      ),
    ),
    child: child,
  );
}
