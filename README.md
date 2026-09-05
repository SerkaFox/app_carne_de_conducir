# Tanya en Coche

Оффлайн-приложение для подготовки к экзамену по теории вождения (permiso B, Испания) с переводом вопросов на русский язык.

*App offline para preparar el examen teórico de conducir (permiso B, España) con traducción de las preguntas al ruso.*

---

## Русский

### О приложении

**Tanya en Coche** — Flutter-приложение для Android, которое помогает русскоязычным ученикам автошколы готовиться к теоретическому экзамену на категорию B в Испании. Все вопросы официального банка DGT переведены на русский язык и снабжены разбором.

### Возможности

- **Экзамен** — 30 вопросов, как на реальном экзамене DGT.
- **Умная тренировка** — 15 вопросов, адаптивно подобранных под слабые места ученика (чем чаще ошибка — тем выше вес вопроса в выборке).
- **Учебник** — 108 уроков теории с объяснениями, разбором типовых ловушек экзамена и мнемоническими подсказками.
- **Перевод на русский** — вопросы, ответы и объяснения переведены заранее и встроены в данные приложения (без обращения к внешним переводчикам).
- **Прогноз сдачи** — оценка вероятности сдачи экзамена на основе истории ответов.
- **Работа офлайн** — весь банк вопросов и учебник хранятся локально, интернет нужен только для проверки обновлений.
- **Автообновление** — при запуске приложение проверяет GitHub Releases этого репозитория и предлагает установить новую версию через стандартный установщик Android.
- **Настройки** — можно указать имя обучающегося (хранится локально на устройстве).

### Технологии

- Flutter / Dart (`lib/main.dart` — вся логика UI, моделей данных и экрана прогресса).
- Данные вопросов и учебника — JSON-файлы в `assets/data/`.
- Нативный код (Kotlin, `android/app/src/main/kotlin/.../MainActivity.kt`) отвечает за:
  - хранение прогресса и имени ученика в `SharedPreferences`;
  - запуск системного установщика APK через `FileProvider`.

### Сборка

Требуется установленный Flutter SDK.

```bash
flutter pub get
flutter build apk --release
```

Готовый APK появится в `build/app/outputs/flutter-apk/app-release.apk`.

### Как устроено автообновление

При старте приложение обращается к
`https://api.github.com/repos/SerkaFox/app_carne_de_conducir/releases/latest`,
сравнивает тег последнего релиза с версией, зашитой в `lib/main.dart` (константа `_appVersion`), и если найдена более новая версия:

1. скачивает `.apk`-файл, приложенный к релизу (asset);
2. открывает стандартный системный установщик Android (`ACTION_VIEW` + `FileProvider`);
3. дальнейшее подтверждение установки — вручную, силами пользователя (это стандартное ограничение Android, автоматическая установка без участия пользователя невозможна без прав системного приложения).

**Чтобы выпустить новую версию:**

1. Обновить `version:` в `pubspec.yaml` **и** константу `_appVersion` в `lib/main.dart` — значения должны совпадать.
2. Собрать релизный APK.
3. Создать на GitHub релиз с тегом `vX.Y.Z` (например, `v1.5.0`) и прикрепить к нему `.apk`-файл как asset.
4. Репозиторий должен оставаться **публичным** — проверка обновлений идёт без токена доступа.

### Дисклеймер

Это неофициальное приложение, не связанное с DGT (Dirección General de Tráfico) или какой-либо автошколой. Актуальность вопросов и перевода не гарантируется — используйте как дополнительный инструмент подготовки, а не единственный источник.

---

## Español

### Sobre la aplicación

**Tanya en Coche** es una aplicación Flutter para Android pensada para ayudar a estudiantes de habla rusa a preparar el examen teórico del permiso B en España. Todas las preguntas del banco oficial de la DGT están traducidas al ruso e incluyen explicaciones.

### Funcionalidades

- **Examen** — 30 preguntas, igual que en el examen real de la DGT.
- **Entrenamiento inteligente** — 15 preguntas seleccionadas de forma adaptativa según los puntos débiles del alumno (cuantos más errores en una pregunta, más peso tiene en la selección).
- **Manual** — 108 lecciones de teoría con explicaciones, trampas típicas del examen y trucos mnemotécnicos.
- **Traducción al ruso** — preguntas, respuestas y explicaciones ya traducidas e incluidas en los datos de la app (sin depender de traductores externos en tiempo real).
- **Predicción de aprobado** — estimación de la probabilidad de aprobar basada en el historial de respuestas.
- **Funciona sin conexión** — todo el banco de preguntas y el manual se almacenan localmente; solo se necesita internet para comprobar actualizaciones.
- **Actualización automática** — al iniciar, la app comprueba los Releases de GitHub de este repositorio y ofrece instalar la nueva versión mediante el instalador estándar de Android.
- **Ajustes** — se puede indicar el nombre del alumno (se guarda localmente en el dispositivo).

### Tecnologías

- Flutter / Dart (`lib/main.dart` — toda la lógica de la interfaz, los modelos de datos y la pantalla de progreso).
- Los datos de preguntas y del manual están en archivos JSON dentro de `assets/data/`.
- El código nativo (Kotlin, `android/app/src/main/kotlin/.../MainActivity.kt`) se encarga de:
  - guardar el progreso y el nombre del alumno en `SharedPreferences`;
  - lanzar el instalador estándar del APK mediante `FileProvider`.

### Compilación

Requiere tener instalado el Flutter SDK.

```bash
flutter pub get
flutter build apk --release
```

El APK resultante aparece en `build/app/outputs/flutter-apk/app-release.apk`.

### Cómo funciona la actualización automática

Al iniciarse, la app consulta
`https://api.github.com/repos/SerkaFox/app_carne_de_conducir/releases/latest`,
compara la etiqueta del último release con la versión definida en `lib/main.dart` (constante `_appVersion`) y, si hay una versión más reciente:

1. descarga el archivo `.apk` adjunto al release (asset);
2. abre el instalador estándar de Android (`ACTION_VIEW` + `FileProvider`);
3. la confirmación final de instalación la realiza el usuario manualmente (es una limitación estándar de Android: no es posible instalar automáticamente sin privilegios de aplicación del sistema).

**Para publicar una nueva versión:**

1. Actualizar `version:` en `pubspec.yaml` **y** la constante `_appVersion` en `lib/main.dart` — deben coincidir.
2. Compilar el APK en modo release.
3. Crear un Release en GitHub con la etiqueta `vX.Y.Z` (por ejemplo, `v1.5.0`) y adjuntar el `.apk` como asset.
4. El repositorio debe permanecer **público** — la comprobación de actualizaciones se hace sin token de acceso.

### Aviso legal

Esta es una aplicación no oficial, sin relación con la DGT (Dirección General de Tráfico) ni con ninguna autoescuela. No se garantiza que las preguntas y traducciones estén siempre actualizadas — úsala como herramienta complementaria de preparación, no como fuente única.
