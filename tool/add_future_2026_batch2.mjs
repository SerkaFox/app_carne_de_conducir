import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { fileURLToPath } from "node:url";

const projectRoot = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  "..",
);
const dataDir = path.join(projectRoot, "assets", "data");

const newId = () => crypto.randomBytes(10).toString("hex");

const source = { kind: "official-material-derived", version: "2026-09-06" };

// Each entry: lesson metadata + its practice questions.
// All grounded in Real Decreto 518/2026 (BOE-A-2026-13889), effective 2026-10-01.
const batch = [
  {
    lessonId: "future_mobile_devices",
    titleRu: "С 01.10.2026: телефон и гарнитура за рулём",
    titleEs: "Móvil y dispositivos de audio al volante",
    theoryRu: [
      "С 1 октября 2026 года использование мобильного телефона, удерживаемого в руке, во время движения полностью запрещено — исключений «на светофоре» или «на пустой дороге» нет.",
      "Разрешены встроенные в шлем сертифицированные беспроводные устройства громкой связи — но только для переговоров или навигации, а не любые наушники.",
      "Обычные наушники и неинтегрированные гарнитуры остаются под запретом.",
    ],
    storyRu:
      "Мотоциклист поставил в шлем сертифицированную гарнитуру для навигатора — это разрешено. А водитель легковушки взял телефон в руку на светофоре — это уже нарушение, даже если машина стоит на месте.",
    examTrapsRu: [
      "Не путай «громкая связь через динамик автомобиля» с телефоном в руке — держать телефон в руке запрещено всегда.",
      "Наушники в шлеме разрешены только если они homologado (сертифицированы) и встроены — обычные Bluetooth-наушники не подходят.",
    ],
    memoryTipRu: "01.10.2026: телефон в руке — никогда; гарнитура в шлеме — только сертифицированная и встроенная.",
    keyTermsEsRu: [
      { es: "manos libres", ru: "громкая связь" },
      { es: "dispositivo homologado", ru: "сертифицированное устройство" },
    ],
    diagram: null,
    questions: [
      {
        question:
          "Mientras se conduce, ¿está permitido sujetar y usar un teléfono móvil con la mano?",
        answers: [
          "No, en ningún caso.",
          "Sí, si el semáforo está en rojo.",
          "Sí, solo en vías urbanas.",
        ],
        correctIndex: 0,
        explanation:
          "DESDE EL 1 DE OCTUBRE DE 2026 EL USO MANUAL DEL TELÉFONO MÓVIL QUEDA COMPLETAMENTE PROHIBIDO MIENTRAS SE CONDUCE, SIN EXCEPCIONES.",
        questionRu:
          "Во время движения разрешено ли держать в руке и пользоваться мобильным телефоном?",
        answersRu: [
          "Нет, ни в каком случае.",
          "Да, если горит красный сигнал светофора.",
          "Да, только в черте города.",
        ],
        explanationRu:
          "С 1 ОКТЯБРЯ 2026 ГОДА ИСПОЛЬЗОВАНИЕ МОБИЛЬНОГО ТЕЛЕФОНА В РУКЕ ВО ВРЕМЯ ДВИЖЕНИЯ ПОЛНОСТЬЮ ЗАПРЕЩЕНО, БЕЗ ИСКЛЮЧЕНИЙ.",
      },
      {
        question:
          "Un motorista lleva en el casco un dispositivo inalámbrico homologado e integrado para intercomunicación y navegación. ¿Está permitido desde el 1 de octubre de 2026?",
        answers: [
          "No, cualquier dispositivo en el casco está prohibido.",
          "Sí, si es un dispositivo homologado e integrado para esos usos.",
          "Solo si circula por autopista.",
        ],
        correctIndex: 1,
        explanation:
          "LA REFORMA PERMITE DISPOSITIVOS INALÁMBRICOS HOMOLOGADOS E INTEGRADOS EN EL CASCO PARA INTERCOMUNICACIÓN O NAVEGACIÓN.",
        questionRu:
          "Мотоциклист использует встроенное в шлем сертифицированное беспроводное устройство для переговоров и навигации. Разрешено ли это с 1 октября 2026 года?",
        answersRu: [
          "Нет, любое устройство в шлеме запрещено.",
          "Да, если это сертифицированное встроенное устройство именно для этих целей.",
          "Только на автомагистрали.",
        ],
        explanationRu:
          "РЕФОРМА РАЗРЕШАЕТ ВСТРОЕННЫЕ СЕРТИФИЦИРОВАННЫЕ БЕСПРОВОДНЫЕ УСТРОЙСТВА В ШЛЕМЕ ДЛЯ ПЕРЕГОВОРОВ ИЛИ НАВИГАЦИИ.",
      },
    ],
  },
  {
    lessonId: "future_vmp_zones",
    titleRu: "С 01.10.2026: где можно ездить на СИМ",
    titleEs: "VMP: por dónde se puede circular",
    theoryRu: [
      "С 1 октября 2026 года СИМ (VMP: электросамокаты и т. п.) полностью запрещены на автомагистралях, скоростных дорогах и travesías (участках шоссе, проходящих через населённые пункты).",
      "На остальных загородных дорогах СИМ может двигаться только по велополосам, защищённым велодорожкам или дорогам, где автомоторным ТС запрещено движение.",
    ],
    storyRu:
      "Турист хотел проехать на арендованном самокате по обочине скоростной дороги, чтобы срезать путь — с октября 2026 года это прямое нарушение: для СИМ такие дороги закрыты полностью, а не только «не рекомендуются».",
    examTrapsRu: [
      "Не путай «запрещено на автомагистрали» с «разрешено по обочине автомагистрали» — для СИМ запрещена сама дорога целиком.",
      "На обычной загородной дороге СИМ можно только там, где выделена велоинфраструктура или запрещены автомоторные ТС — не по любой обочине.",
    ],
    memoryTipRu: "01.10.2026: СИМ — никогда на автомагистрали/скоростной/travesía, вне города — только по велоинфраструктуре.",
    keyTermsEsRu: [
      { es: "travesía", ru: "участок шоссе в населённом пункте" },
      { es: "vía ciclista protegida", ru: "защищённая велодорожка" },
    ],
    diagram: "vmp.svg",
    questions: [
      {
        question:
          "Desde el 1 de octubre de 2026, ¿puede circular un VMP por autopistas, autovías o travesías?",
        answers: [
          "No, en ningún caso.",
          "Sí, si lleva casco y chaleco.",
          "Sí, si circula por el arcén.",
        ],
        correctIndex: 0,
        explanation:
          "EL ARTÍCULO 38 PROHÍBE LA CIRCULACIÓN DE VMP POR AUTOPISTAS, AUTOVÍAS Y TRAVESÍAS.",
        questionRu:
          "С 1 октября 2026 года может ли СИМ двигаться по автомагистрали, скоростной дороге или travesía?",
        answersRu: [
          "Нет, ни при каких условиях.",
          "Да, если есть шлем и жилет.",
          "Да, если ехать по обочине.",
        ],
        explanationRu:
          "СТАТЬЯ 38 ЗАПРЕЩАЕТ ДВИЖЕНИЕ СИМ ПО АВТОМАГИСТРАЛЯМ, СКОРОСТНЫМ ДОРОГАМ И TRAVESÍAS.",
      },
      {
        question:
          "En una vía interurbana que no es autopista, autovía ni travesía, ¿por dónde puede circular un VMP desde octubre de 2026?",
        answers: [
          "Solo por carriles-bici, vías ciclistas protegidas o vías donde esté prohibida la circulación de vehículos a motor.",
          "Por cualquier carril, igual que un turismo.",
          "Únicamente por el arcén izquierdo.",
        ],
        correctIndex: 0,
        explanation:
          "FUERA DE AUTOPISTAS, AUTOVÍAS Y TRAVESÍAS, EL VMP SOLO PUEDE USAR CARRILES-BICI, VÍAS CICLISTAS PROTEGIDAS U OTRAS VÍAS DONDE LOS VEHÍCULOS A MOTOR TENGAN PROHIBIDA LA CIRCULACIÓN.",
        questionRu:
          "На загородной дороге, которая не является автомагистралью, скоростной дорогой или travesía, где может двигаться СИМ с октября 2026 года?",
        answersRu: [
          "Только по велополосам, защищённым велодорожкам или дорогам, где движение автомоторных ТС запрещено.",
          "По любой полосе наравне с легковым автомобилем.",
          "Только по левой обочине.",
        ],
        explanationRu:
          "ВНЕ АВТОМАГИСТРАЛЕЙ, СКОРОСТНЫХ ДОРОГ И TRAVESÍAS СИМ МОЖЕТ ДВИГАТЬСЯ ТОЛЬКО ПО ВЕЛОПОЛОСАМ, ЗАЩИЩЁННЫМ ВЕЛОДОРОЖКАМ ИЛИ ДРУГИМ ДОРОГАМ, ГДЕ АВТОМОТОРНЫМ ТС ЗАПРЕЩЕНО ДВИЖЕНИЕ.",
      },
    ],
  },
  {
    lessonId: "future_cyclist_priority",
    titleRu: "С 01.10.2026: приоритет велосипедиста",
    titleEs: "Prioridad del ciclista",
    theoryRu: [
      "С 1 октября 2026 года велосипедист, движущийся по велополосе, велопереходу или обочине, имеет приоритет перед транспортным средством, которое поворачивает или пересекает его траекторию.",
      "Если автомобиль собирается повернуть, а рядом прямо едет велосипедист, приоритет — у велосипедиста, движущегося прямо.",
    ],
    storyRu:
      "Водитель включил поворотник и начал поворот направо, не заметив велосипедиста на велополосе. С октября 2026 года правило прямо на его стороне: приоритет у велосипедиста, движущегося прямо.",
    examTrapsRu: [
      "Приоритет действует именно когда велосипедист на велополосе/велопереходе/обочине — это не отменяет общих правил перекрёстков.",
    ],
    memoryTipRu: "01.10.2026: велосипедист прямо — приоритет над поворачивающим ТС.",
    keyTermsEsRu: [{ es: "paso ciclista", ru: "велопереход" }],
    diagram: "bike_turn_conflict.svg",
    questions: [
      {
        question:
          "Desde octubre de 2026, si un ciclista circula por un carril-bici, un paso ciclista o el arcén, ¿tiene prioridad frente a un vehículo que gira o cruza su trayectoria?",
        answers: ["Sí.", "No, nunca.", "Solo si lleva casco."],
        correctIndex: 0,
        explanation:
          "EL ARTÍCULO 64 RECONOCE PRIORIDAD AL CICLISTA QUE CIRCULA POR CARRIL-BICI, PASO CICLISTA O ARCÉN.",
        questionRu:
          "С октября 2026 года, если велосипедист едет по велополосе, велопереходу или обочине, есть ли у него приоритет перед ТС, которое поворачивает или пересекает его путь?",
        answersRu: ["Да.", "Нет, никогда.", "Только если он в шлеме."],
        explanationRu:
          "СТАТЬЯ 64 ПРИЗНАЁТ ПРИОРИТЕТ ВЕЛОСИПЕДИСТА, ДВИЖУЩЕГОСЯ ПО ВЕЛОПОЛОСЕ, ВЕЛОПЕРЕХОДУ ИЛИ ОБОЧИНЕ.",
      },
      {
        question:
          "Un turismo va a girar y hay un ciclista circulando de frente muy cerca, por su carril. ¿Quién tiene prioridad?",
        answers: [
          "El ciclista que circula de frente.",
          "El turismo que gira, siempre.",
          "Quien toque el claxon primero.",
        ],
        correctIndex: 0,
        explanation:
          "LA REFORMA DA PRIORIDAD AL CICLISTA QUE CIRCULA DE FRENTE CUANDO UN VEHÍCULO VA A GIRAR CERCA DE ÉL.",
        questionRu:
          "Легковой автомобиль собирается повернуть, а рядом по своей полосе прямо едет велосипедист. У кого приоритет?",
        answersRu: [
          "У велосипедиста, который едет прямо.",
          "У поворачивающего автомобиля — всегда.",
          "У того, кто первым посигналит.",
        ],
        explanationRu:
          "РЕФОРМА ДАЁТ ПРИОРИТЕТ ВЕЛОСИПЕДИСТУ, ДВИЖУЩЕМУСЯ ПРЯМО, КОГДА РЯДОМ ПОВОРАЧИВАЕТ ТРАНСПОРТНОЕ СРЕДСТВО.",
      },
    ],
  },
  {
    lessonId: "future_urban_cycling",
    titleRu: "С 01.10.2026: велосипед в городе",
    titleEs: "Bicicleta en la ciudad",
    theoryRu: [
      "С 1 октября 2026 года дети младше 12 лет могут ехать по тротуару, только если это разрешает муниципальное постановление и рядом идёт сопровождающий взрослый пешком.",
      "Автомоторное транспортное средство обязано соблюдать минимум 5 метров дистанции от велосипедиста, едущего впереди по городской дороге.",
    ],
    storyRu:
      "Мама с восьмилетним сыном на велосипеде идут рядом по тротуару, где это разрешено местным постановлением, — это правильно и законно с октября 2026 года. Взрослый в одиночку так ехать по тротуару не может.",
    examTrapsRu: [
      "Разрешение на тротуар для детей до 12 лет действует только вместе с муниципальным постановлением и сопровождением взрослого — это не общее универсальное право.",
      "5 метров — это минимум для авто позади велосипедиста в городе, а не расстояние при обгоне сбоку (там действует правило 1,5 метра).",
    ],
    memoryTipRu: "01.10.2026: тротуар — детям до 12 лет с сопровождением (если разрешено); дистанция сзади от велосипедиста в городе — 5 метров.",
    keyTermsEsRu: [{ es: "acera", ru: "тротуар" }],
    diagram: null,
    questions: [
      {
        question:
          "Desde octubre de 2026, en vías urbanas, ¿pueden los menores de 12 años circular en bicicleta por la acera?",
        answers: [
          "Sí, si lo permite la ordenanza municipal y van acompañados de un adulto a pie.",
          "Sí, siempre y sin ninguna condición.",
          "No, en ningún caso.",
        ],
        correctIndex: 0,
        explanation:
          "LA REFORMA PERMITE A MENORES DE 12 AÑOS CIRCULAR POR LA ACERA SI LO PERMITE LA ORDENANZA MUNICIPAL, ACOMPAÑADOS DE UN ADULTO A PIE.",
        questionRu:
          "С октября 2026 года могут ли дети младше 12 лет ехать на велосипеде по тротуару в городе?",
        answersRu: [
          "Да, если это разрешено муниципальным постановлением и они едут в сопровождении взрослого пешком.",
          "Да, всегда и без каких-либо условий.",
          "Нет, ни в каком случае.",
        ],
        explanationRu:
          "РЕФОРМА РАЗРЕШАЕТ ДЕТЯМ МЛАДШЕ 12 ЛЕТ ЕХАТЬ ПО ТРОТУАРУ, ЕСЛИ ЭТО ДОПУСКАЕТ МУНИЦИПАЛЬНОЕ ПОСТАНОВЛЕНИЕ И РЯДОМ ИДЁТ СОПРОВОЖДАЮЩИЙ ВЗРОСЛЫЙ.",
      },
      {
        question:
          "¿Qué separación mínima debe mantener un vehículo a motor respecto a un ciclista que circula delante, en vía urbana, según la reforma?",
        answers: [
          "5 metros.",
          "1 metro.",
          "No se exige ninguna distancia mínima en ciudad.",
        ],
        correctIndex: 0,
        explanation:
          "LA REFORMA EXIGE UNA SEPARACIÓN MÍNIMA DE 5 METROS RESPECTO AL CICLISTA QUE CIRCULA DELANTE EN VÍA URBANA.",
        questionRu:
          "Какую минимальную дистанцию должно соблюдать автомоторное ТС от велосипедиста, едущего впереди по городской дороге, согласно реформе?",
        answersRu: [
          "5 метров.",
          "1 метр.",
          "Никакая минимальная дистанция в городе не требуется.",
        ],
        explanationRu:
          "РЕФОРМА ТРЕБУЕТ МИНИМАЛЬНУЮ ДИСТАНЦИЮ 5 МЕТРОВ ОТ ВЕЛОСИПЕДИСТА, ЕДУЩЕГО ВПЕРЕДИ, В ГОРОДСКИХ УСЛОВИЯХ.",
      },
    ],
  },
  {
    lessonId: "future_bike_passengers",
    titleRu: "С 01.10.2026: ребёнок-пассажир на велосипеде",
    titleEs: "Transporte de menores en bicicleta",
    theoryRu: [
      "С 1 октября 2026 года взрослый велосипедист может перевозить ребёнка весом до 22 кг в качестве пассажира, только если он сидит в подходящем закреплённом сиденье.",
      "Перевозка без сиденья (на руле, багажнике без крепления и т. п.) не допускается.",
    ],
    storyRu:
      "Отец купил специальное детское велокресло и закрепил его сзади — с октября 2026 года это единственный законный способ везти ребёнка весом до 22 кг на велосипеде.",
    examTrapsRu: [
      "22 кг — это верхний предел веса ребёнка для сиденья, а не рекомендация «чем меньше, тем лучше».",
      "Перевозить ребёнка может только взрослый велосипедист, а не другой несовершеннолетний.",
    ],
    memoryTipRu: "01.10.2026: ребёнок-пассажир на велосипеде — до 22 кг и только в сиденье, велосипедист — взрослый.",
    keyTermsEsRu: [{ es: "asiento adecuado", ru: "подходящее сиденье" }],
    diagram: "child_seat.svg",
    questions: [
      {
        question:
          "Un ciclista adulto quiere llevar a un niño de 15 kg como pasajero. ¿En qué condiciones lo permite la reforma desde octubre de 2026?",
        answers: [
          "En un asiento adecuado, sujeto a la bicicleta.",
          "Sentado sobre el manillar, sin sujeción.",
          "De pie sobre las pedaladas traseras.",
        ],
        correctIndex: 0,
        explanation:
          "LA REFORMA PERMITE TRANSPORTAR MENORES DE HASTA 22 KG EN UN ASIENTO ADECUADO, SI EL CICLISTA ES ADULTO.",
        questionRu:
          "Взрослый велосипедист хочет перевозить ребёнка весом 15 кг в качестве пассажира. При каких условиях это разрешено реформой с октября 2026 года?",
        answersRu: [
          "В подходящем сиденье, закреплённом на велосипеде.",
          "Сидя на руле без фиксации.",
          "Стоя на задних педалях.",
        ],
        explanationRu:
          "РЕФОРМА РАЗРЕШАЕТ ПЕРЕВОЗИТЬ ДЕТЕЙ ДО 22 КГ В ПОДХОДЯЩЕМ СИДЕНЬЕ, ЕСЛИ ВЕЛОСИПЕДИСТ — ВЗРОСЛЫЙ.",
      },
      {
        question:
          "¿Cuál es el peso máximo establecido por la reforma para transportar a un menor como pasajero en bicicleta?",
        answers: ["22 kg.", "10 kg.", "No hay límite de peso."],
        correctIndex: 0,
        explanation:
          "EL LÍMITE ESTABLECIDO POR LA REFORMA ES DE 22 KG PARA EL MENOR TRANSPORTADO EN ASIENTO DE BICICLETA.",
        questionRu:
          "Какой максимальный вес установлен реформой для перевозки ребёнка-пассажира на велосипеде?",
        answersRu: ["22 кг.", "10 кг.", "Ограничения по весу нет."],
        explanationRu:
          "УСТАНОВЛЕННЫЙ РЕФОРМОЙ ПРЕДЕЛ СОСТАВЛЯЕТ 22 КГ ДЛЯ РЕБЁНКА, ПЕРЕВОЗИМОГО В ВЕЛОСИПЕДНОМ СИДЕНЬЕ.",
      },
    ],
  },
  {
    lessonId: "future_pedestrian_rules",
    titleRu: "С 01.10.2026: пешеход на загородной дороге",
    titleEs: "El peatón en carretera interurbana",
    theoryRu: [
      "С 1 октября 2026 года на загородной дороге без тротуара пешеходы должны идти по левой обочине, навстречу движению транспорта, если такая обочина есть.",
      "Пешеходам запрещено находиться на автомагистралях и скоростных дорогах, кроме случаев крайней необходимости.",
    ],
    storyRu:
      "У машины кончился бензин на скоростной дороге, и водителю пришлось выйти и дойти до ближайшего съезда — это как раз тот исключительный случай крайней необходимости, который допускает реформа.",
    examTrapsRu: [
      "«Левая обочина, навстречу движению» — это именно для загородных дорог без тротуара, а не общее правило для города.",
      "Запрет для пешеходов на автомагистрали — почти абсолютный, а не «только ночью» или «только без жилета».",
    ],
    memoryTipRu: "01.10.2026: без тротуара — по левой обочине навстречу движению; на автомагистрали пешеходам не место.",
    keyTermsEsRu: [{ es: "arcén izquierdo", ru: "левая обочина" }],
    diagram: "pedestrian_crossing.svg",
    questions: [
      {
        question:
          "En una carretera interurbana sin acera, ¿por dónde deben circular los peatones según la reforma, cuando esté disponible?",
        answers: [
          "Por el arcén izquierdo, en sentido contrario al tráfico.",
          "Por el arcén derecho, en el mismo sentido que el tráfico.",
          "Por el centro del carril derecho.",
        ],
        correctIndex: 0,
        explanation:
          "LA REFORMA ESTABLECE QUE LOS PEATONES USEN EL ARCÉN IZQUIERDO, EN SENTIDO CONTRARIO AL TRÁFICO, CUANDO ESTÉ DISPONIBLE.",
        questionRu:
          "На загородной дороге без тротуара, по какой стороне должны идти пешеходы согласно реформе, если она доступна?",
        answersRu: [
          "По левой обочине, навстречу движению транспорта.",
          "По правой обочине, по направлению движения транспорта.",
          "По центру правой полосы.",
        ],
        explanationRu:
          "РЕФОРМА УСТАНАВЛИВАЕТ, ЧТО ПЕШЕХОДЫ ИДУТ ПО ЛЕВОЙ ОБОЧИНЕ, НАВСТРЕЧУ ДВИЖЕНИЮ, ЕСЛИ ОНА ЕСТЬ.",
      },
      {
        question:
          "¿Está permitido a los peatones circular por autopistas o autovías desde octubre de 2026?",
        answers: [
          "No, salvo casos excepcionales de estricta necesidad.",
          "Sí, siempre que lleven chaleco reflectante.",
          "Sí, solo de día.",
        ],
        correctIndex: 0,
        explanation:
          "LA REFORMA PROHÍBE A LOS PEATONES CIRCULAR POR AUTOPISTAS Y AUTOVÍAS, SALVO CASOS DE ESTRICTA NECESIDAD.",
        questionRu:
          "Разрешено ли пешеходам находиться на автомагистрали или скоростной дороге с октября 2026 года?",
        answersRu: [
          "Нет, кроме исключительных случаев крайней необходимости.",
          "Да, если на них светоотражающий жилет.",
          "Да, но только днём.",
        ],
        explanationRu:
          "РЕФОРМА ЗАПРЕЩАЕТ ПЕШЕХОДАМ НАХОДИТЬСЯ НА АВТОМАГИСТРАЛЯХ И СКОРОСТНЫХ ДОРОГАХ, КРОМЕ СЛУЧАЕВ КРАЙНЕЙ НЕОБХОДИМОСТИ.",
      },
    ],
  },
  {
    lessonId: "future_overtake_vulnerable",
    titleRu: "С 01.10.2026: обгон уязвимых участников",
    titleEs: "Adelantamiento a usuarios vulnerables",
    theoryRu: [
      "С 1 октября 2026 года правило минимальной боковой дистанции 1,5 метра при обгоне на загородной дороге распространяется не только на велосипедистов, но и на пешеходов, животных, мопеды и СИМ.",
      "В зонах, где обгон обычно запрещён, разрешается на умеренной скорости и без создания опасности обогнать неисправное транспортное средство, велосипедиста, мопед, СИМ или пешехода.",
    ],
    storyRu:
      "На узкой дороге со сплошной линией разметки впереди неисправная машина с аварийкой — с октября 2026 года реформа прямо разрешает аккуратно её объехать, даже там, где обгон обычно запрещён.",
    examTrapsRu: [
      "1,5 метра — это боковая дистанция для всех уязвимых участников, а не только для велосипедистов.",
      "Разрешение обгонять в зоне запрета касается конкретно неисправных ТС и уязвимых участников — это не общее снятие запрета на обгон.",
    ],
    memoryTipRu: "01.10.2026: 1,5 м сбоку — для всех уязвимых участников; в зоне запрета обгона можно аккуратно объехать препятствие/уязвимого участника.",
    keyTermsEsRu: [{ es: "usuario vulnerable", ru: "уязвимый участник движения" }],
    diagram: "overtake_cyclist.svg",
    questions: [
      {
        question:
          "Desde octubre de 2026, al adelantar a un peatón, animal o ciclomotor en vía interurbana, ¿qué separación lateral mínima debe respetar el conductor?",
        answers: [
          "1,5 metros.",
          "0,5 metros.",
          "No se exige separación si se reduce la velocidad.",
        ],
        correctIndex: 0,
        explanation:
          "LA REFORMA EXTIENDE LA SEPARACIÓN LATERAL MÍNIMA DE 1,5 METROS A TODOS LOS USUARIOS VULNERABLES: PEATONES, ANIMALES, CICLOMOTORES, CICLISTAS Y VMP.",
        questionRu:
          "С октября 2026 года при обгоне пешехода, животного или мопеда на загородной дороге, какую минимальную боковую дистанцию должен соблюдать водитель?",
        answersRu: [
          "1,5 метра.",
          "0,5 метра.",
          "Дистанция не требуется, если снизить скорость.",
        ],
        explanationRu:
          "РЕФОРМА РАСПРОСТРАНЯЕТ МИНИМАЛЬНУЮ БОКОВУЮ ДИСТАНЦИЮ 1,5 МЕТРА НА ВСЕХ УЯЗВИМЫХ УЧАСТНИКОВ: ПЕШЕХОДОВ, ЖИВОТНЫХ, МОПЕДЫ, ВЕЛОСИПЕДИСТОВ И СИМ.",
      },
      {
        question:
          "En un tramo donde el adelantamiento está prohibido, ¿puede un conductor adelantar a un vehículo averiado detenido en la calzada?",
        answers: [
          "Sí, a velocidad moderada y sin poner en peligro a nadie.",
          "No, en ningún caso.",
          "Solo si el vehículo averiado tiene las luces de emergencia apagadas.",
        ],
        correctIndex: 0,
        explanation:
          "LA REFORMA PERMITE ADELANTAR VEHÍCULOS AVERIADOS, CICLISTAS, CICLOMOTORES, VMP O PEATONES EN ZONAS DE PROHIBICIÓN DE ADELANTAMIENTO, SIEMPRE A VELOCIDAD MODERADA Y SIN PELIGRO.",
        questionRu:
          "На участке, где обгон запрещён, может ли водитель обогнать неисправное транспортное средство, остановившееся на проезжей части?",
        answersRu: [
          "Да, на умеренной скорости и не создавая опасности.",
          "Нет, ни в каком случае.",
          "Только если у неисправного ТС выключена аварийная сигнализация.",
        ],
        explanationRu:
          "РЕФОРМА РАЗРЕШАЕТ ОБГОНЯТЬ НЕИСПРАВНЫЕ ТС, ВЕЛОСИПЕДИСТОВ, МОПЕДЫ, СИМ ИЛИ ПЕШЕХОДОВ В ЗОНАХ ЗАПРЕТА ОБГОНА, ВСЕГДА НА УМЕРЕННОЙ СКОРОСТИ И БЕЗ ОПАСНОСТИ.",
      },
    ],
  },
  {
    lessonId: "future_school_bus_speed",
    titleRu: "С 01.10.2026: скорость школьных автобусов",
    titleEs: "Velocidad del transporte escolar",
    theoryRu: [
      "С 1 октября 2026 года транспортные средства школьного транспорта или перевозки несовершеннолетних снижают максимальную скорость на 10 км/ч относительно общего лимита для своей категории.",
      "Автобус с пассажирами, стоящими или без сертифицированных ремней безопасности, не может превышать 80 км/ч ни на одной загородной дороге, включая автомагистрали.",
    ],
    storyRu:
      "Школьный автобус выехал на автомагистраль, где для обычных автобусов лимит 100 км/ч, — но в этом автобусе часть детей едут стоя, поэтому с октября 2026 года его максимум — 80 км/ч, а не общий лимит дороги.",
    examTrapsRu: [
      "Снижение на 10 км/ч для школьного транспорта и лимит 80 км/ч для автобусов с пассажирами стоя — это два разных правила, которые могут применяться одновременно.",
      "80 км/ч действует на любой загородной дороге, включая автомагистрали и скоростные, а не только на обычных шоссе.",
    ],
    memoryTipRu: "01.10.2026: школьный транспорт — минус 10 км/ч от лимита; автобус с пассажирами стоя — максимум 80 км/ч везде за городом.",
    keyTermsEsRu: [{ es: "transporte escolar", ru: "школьный транспорт" }],
    diagram: "speed_limits.svg",
    questions: [
      {
        question:
          "Desde octubre de 2026, ¿cómo se ve afectada la velocidad máxima de un vehículo de transporte escolar o de menores respecto al límite genérico de su categoría?",
        answers: [
          "Se reduce en 10 km/h.",
          "No cambia respecto al límite genérico.",
          "Se reduce a la mitad.",
        ],
        correctIndex: 0,
        explanation:
          "LOS VEHÍCULOS DE TRANSPORTE ESCOLAR Y DE MENORES REDUCEN SU VELOCIDAD MÁXIMA EN 10 KM/H RESPECTO AL LÍMITE GENÉRICO DE SU CATEGORÍA.",
        questionRu:
          "С октября 2026 года как меняется максимальная скорость транспортного средства школьного транспорта или перевозки несовершеннолетних относительно общего лимита для его категории?",
        answersRu: [
          "Снижается на 10 км/ч.",
          "Не меняется относительно общего лимита.",
          "Снижается вдвое.",
        ],
        explanationRu:
          "ТРАНСПОРТНЫЕ СРЕДСТВА ШКОЛЬНОГО ТРАНСПОРТА И ПЕРЕВОЗКИ НЕСОВЕРШЕННОЛЕТНИХ СНИЖАЮТ МАКСИМАЛЬНУЮ СКОРОСТЬ НА 10 КМ/Ч ОТНОСИТЕЛЬНО ОБЩЕГО ЛИМИТА ДЛЯ СВОЕЙ КАТЕГОРИИ.",
      },
      {
        question:
          "Un autobús con pasajeros de pie o sin cinturón de seguridad homologado, ¿qué velocidad máxima tiene en cualquier vía interurbana desde octubre de 2026?",
        answers: ["80 km/h.", "100 km/h.", "120 km/h."],
        correctIndex: 0,
        explanation:
          "LA REFORMA FIJA 80 KM/H COMO VELOCIDAD MÁXIMA EN TODA VÍA INTERURBANA PARA AUTOBUSES CON PASAJEROS DE PIE O SIN CINTURÓN HOMOLOGADO.",
        questionRu:
          "Автобус с пассажирами, стоящими или без сертифицированных ремней безопасности, — какая у него максимальная скорость на любой загородной дороге с октября 2026 года?",
        answersRu: ["80 км/ч.", "100 км/ч.", "120 км/ч."],
        explanationRu:
          "РЕФОРМА УСТАНАВЛИВАЕТ 80 КМ/Ч КАК МАКСИМАЛЬНУЮ СКОРОСТЬ НА ЛЮБОЙ ЗАГОРОДНОЙ ДОРОГЕ ДЛЯ АВТОБУСОВ С ПАССАЖИРАМИ СТОЯ ИЛИ БЕЗ СЕРТИФИЦИРОВАННЫХ РЕМНЕЙ.",
      },
    ],
  },
];

const futureQuestionsPath = path.join(dataDir, "questions_b_future.json");
const lessonsPath = path.join(dataDir, "textbook_lessons.json");
const manifestPath = path.join(dataDir, "integrated_manifest.json");

const futureQuestions = JSON.parse(fs.readFileSync(futureQuestionsPath, "utf8"));
const lessons = JSON.parse(fs.readFileSync(lessonsPath, "utf8"));
const manifest = JSON.parse(fs.readFileSync(manifestPath, "utf8"));

let addedQuestions = 0;
let addedLessons = 0;

for (const item of batch) {
  const practiceQuestionIds = [];
  for (const q of item.questions) {
    const id = newId();
    practiceQuestionIds.push(id);
    futureQuestions.push({
      id,
      category: "B",
      question: q.question,
      answers: q.answers,
      correctIndex: q.correctIndex,
      explanation: q.explanation,
      image: null,
      source,
      status: "future",
      effectiveFrom: "2026-10-01",
      teacherExplanationRu: null,
      whyOtherAnswersWrongRu: [],
      reasoningStepsRu: [],
      memoryTipRu: null,
      keyTermsEsRu: [],
      needsLegalReview: false,
      reviewNoteRu: null,
      primaryLessonId: item.lessonId,
      secondaryLessonIds: [],
      patchAction: null,
      patchReasonRu: null,
      questionRu: q.questionRu,
      answersRu: q.answersRu,
      explanationRu: q.explanationRu,
    });
    addedQuestions++;
  }

  lessons.push({
    sectionId: "19_future_2026_10",
    lessonId: item.lessonId,
    titleRu: item.titleRu,
    titleEs: item.titleEs,
    theoryRu: item.theoryRu,
    storyRu: item.storyRu,
    examTrapsRu: item.examTrapsRu,
    memoryTipRu: item.memoryTipRu,
    keyTermsEsRu: item.keyTermsEsRu,
    sourceRefs: ["BOE_RD518_2026"],
    effectiveFrom: "2026-10-01",
    active: false,
    diagram: item.diagram,
    questionCount: practiceQuestionIds.length,
    practiceQuestionIds,
    heroAsset: item.diagram
      ? { type: "diagram", path: `assets/diagrams/${item.diagram}` }
      : null,
    status: "future",
    studyVisible: true,
    examEligibleNow: false,
    badgeRu: "Вступает 01.10.2026",
    introNoticeRu:
      "Это правило ещё не действует сегодня, но его стоит выучить заранее: с 1 октября 2026 года оно станет актуальным.",
  });
  addedLessons++;
}

fs.writeFileSync(futureQuestionsPath, JSON.stringify(futureQuestions, null, 2) + "\n", "utf8");
fs.writeFileSync(lessonsPath, JSON.stringify(lessons, null, 2) + "\n", "utf8");

manifest.futureQuestions = futureQuestions.length;
manifest.lessons = lessons.length;
manifest.generatedAt = new Date().toISOString();
fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2) + "\n", "utf8");

console.log(`Added ${addedQuestions} questions and ${addedLessons} lessons.`);
console.log(`Future questions total: ${futureQuestions.length}`);
console.log(`Lessons total: ${lessons.length}`);
