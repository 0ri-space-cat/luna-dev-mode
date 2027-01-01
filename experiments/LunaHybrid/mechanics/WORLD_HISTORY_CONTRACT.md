# Общая история мира 3D / Эхо времени

Единый `WorldHistory3D` регистрирует завершённые физические мировые тики
по настоящим симуляционным секундам `WorldClock`: не более одной записи
в секунду, без придумывания пропущенных кадров. Хранение ограничено 75
симуляционными секундами, 76 записями и 24 МиБ. Снимки хранятся как
неизменяемые JSON-байты; при чтении выдаётся независимая декодированная
копия. Свидетельство процесса содержит текущую физическую
идентичность, адрес и ревизию; для укоренённых деревьев также хеш
проверяемого состояния, а не второй ряд координат.

Снимок версии 1 включает текущие позиции/скорости игрока, живых тел и
независимых лунных копий, параметры и фактический размер, HP/QoL-поля,
цвет, доступные таймеры стихий/стазиса, импульс стазиса, состояние
зарегистрированных артефактов и владения, конфигурации физических
палочек, активный инструмент, ману/кулдауны, парк портальных апертур,
параметры времени/гравитации, часть счётчиков озера и технического
бюджета. Запись после реального тика озера содержит действительные
позы, а не вычисленную задним числом историю.

Эхо времени (6) читает исключительно прежнюю позицию того же живого
тела из этого общего снимка, с непрерывным свидетельством до текущего
момента. Хранение, смена адреса/транзит, смерть/возрождение и аварийный
возврат разрывают историю; старый процессный экземпляр не может
подменить новый. Проверяются близость цели (150 исходных единиц),
локальный путь к старой позиции (200), постоянная сухая опора,
свободное место текущего физического размера и резервирование портала.
Сохраняются текущие параметры, цвет, здоровье и реальный RID. Как
в исходном F6, прежние скорости не восстанавливаются: при локальном
переносе гасится текущий импульс. Мана 18, кулдаун 5 с только после
принятого переноса. Мощность — 1–60 симуляционных секунд из настоящей
физической палочки.

## Не является готовым сохранением/REWIND

`restore_ready=false` выставляется явно. Не существует кнопки,
которая выдаёт этот частичный снимок за полноценное восстановление.
Для глобальной Кнопки времени следующим этапом нужен версионированный
полный паспорт мира и атомарная загрузка в проверенную staging-сцену:
точные составы и адреса всех сущностей/инструментов (включая
ленивые записи), меняемая геометрия, события/знания, все таймеры и AI
состояния, проектильные и портальные транзакции/резервации, озёрные
births, ледяные поверхности, активная погода/краска/иллюзии, контакты,
временные эффекты и скриптовые установленные состояния. История
должна переживать действительные откаты только после принятого полного
восстановления, а процессные свидетельства должны начинаться заново
на новом физическом экземпляре. До этого Кнопка времени не открывается.

Проверка `qa/time_echo_3d.gd`: 30/60 Гц, действительные E, макание
физической палочки в озере, редактор другой палочки, мощность 3,
обмен E, Shift+ЛКМ. Недостаточная история, импульс, неизменяемость
снимка, совместимость RID/HP/цвета/времени, занятая позиция, стена,
краткий stow/release между записями, темп .5. Нативная художественная
проверка Эха отдельно от этого пакета.

## P3: проверенное ограниченное атомарное восстановление

Новая запись `core_restore_ready` означает **кандидат для ограниченного
восстановления**, не готовность глобального REWIND. Отдельный паспорт
`core` лежит в том же неизменяемом снимке мира. Вызов
`restore_checkpoint(choice)` принимает только существующую отметку и
текущую ветку истории; заново читает байты, не доверяя изменяемому
`choice.state`. Штатная Кнопка времени по-прежнему не открыта:
`restore_ready=false`, пользовательской команды полного восстановления
в этом пакете нет.

Поддерживается та же сцена/адрес, та же физическая Луна на постоянной
опоре, тот же набор экземпляров фауны и уже созданных артефактов. Для
каждого ID проверяется процессная идентичность. Поддерживаются реальные
положение и скорость, параметры и размер коллизии, масса, здоровье,
поза/цвет фауны, состояние покебола, двух физических палочек и их
профилей, переносимые или лежащие инструменты, параметры обычного
мирового времени и гравитации, мана и кулдауны, фаза регенерации при
неизменном составе модулей. Свойства и положение не восстанавливаются
путём создания другой сущности. Реальный движок получает ненулевой
канонический импульс твёрдого тела в следующем native solver callback.

До изменения мира проверяются схема, размеры, реальные статические
препятствия, свободное место целевых коллизий, взаимное перекрытие,
идентичность и владение. Для лежащей коробчатой коллизии инструмента
допускается только её действительная верхняя опора в пределах
контактного допуска движка; другие препятствия остаются блокирующими.
Перед применением захватывается и отдельно валидируется настоящий
текущий rollback. При несоответствии постусловия он применяется обратно;
отклонённая операция не меняет отметку/ветку истории. Только после
проверенного коммита уничтожаются будущие записи, реальное симуляционное
время восстанавливается, номер ветки меняется и процессные свидетели
Эха не пересекают откат. Текущее техническое давление и журнал
Сверхновой не перематываются, как в F6.

Ограничения намеренно консервативны: не восстанавливаются изменившийся
состав/адрес, клоны, полёт CharacterBody Луны, активный транзит/порталы,
развёрнутые двери, активная магия/стазис/заморозка/перекраска/фантом,
появление копий, сменившийся переносимый модуль. Если подключены
карманы, занятое взаимодействие или изменившееся содержимое не
поддерживается, неизменённые физические записи остаются теми же.
Активная музыка/сон или временное притяжение от флейты не
перематываются до отдельного паспорта. Не выдавать этот контракт за
полную игру или кнопку глобального отката: дополнительно необходимы
атомарное staging-восстановление состава мира, активных механик,
адресов, любых новых подсистем и проверка пользовательского интерфейса.

QA: `world_restore_3d.gd` — действительная F5 сцена, реальное кольцо
и перетаскивание физического инструмента, запрет изменённого состава
и настоящей стены, fault injection только в тестовом подклассе после
реального применения для проверки rollback, неизменяемый выбор,
та же физическая идентичность и владение, реальные свойства и часы,
отклонение старой ветки. `world_restore_spell_composition.gd` —
действительное макание палочки, настройка Эха/Сверхновой в штатном
редакторе, обмен E, Shift+ЛКМ двух настоящих эффектов, отказ во
время активного эффекта и восстановление после завершения,
сохранение технического давления, профиля и обеих физических палочек.

При подключении каталога, штампа, лаборатории и Тамагочи частичный
restore также запрещён во время их активных транзакций, размещённых
отметок/занятого слота штампа, алхимических полётов/таймеров и открытых
окон. Неизменность знаний каталога, выученных рецептов/счётчика и RNG
лаборатории, ухода каждого фактического питомца и двух тем оформления
проверяется отдельным fingerprint из того же снимка. Карман с
выбранным предметом либо активной передачей также блокирует операцию.

## P3: структурный поднабор — обычная форма Каталога

Теперь ограниченное ядро дополнительно принимает один реальный класс
изменения состава: **форма фауны, фактически напечатанная Каталогом**
после успешной транзакции создания, в том же адресе. Метка
`catalog_printed` выдаётся только настоящим обработчиком Каталога.
Обычные лисы, черепахи и аксолотли без установленных компонентов,
питомческого ухода, особых ролей/тегов, хранения и иных неподдержанных
отношений могут быть удалены или воссозданы по действительному
снимку. Никакой другой SPAWN, авторская особь, модульный носитель,
клон или обманутое совпадение ID не получает эту возможность.
Неизменённые знания Каталога, карманы и общий модульный банк
по-прежнему проверяются, фактическое оформление питомцев не теряется.
Незавершённая печать и её видимое появление блокируют restore.

Для существующих в обоих состояниях тел сохраняется прежний настоящий
процессный экземпляр и его RID. Для исчезнувшей формы проверяются
логический ID и происхождение, точный паспорт параметров/компонентов,
актуальная геометрия будущей капсулы, режим ИИ, состояние погони,
цвет/размер/здоровье, настоящий прежний импульс и совместимость
снимка со всеми текущими артефактами/соседями. До изменения мира
новая форма не находится в физической сцене. После валидации обеих
сторон (цель и rollback) создаётся новый настоящий RigidBody с тем же
логическим ID и **новым** процессным экземпляром/RID. Никакой
старый RID не копируется и не выдаётся за сохранившееся тело. В
следующем callback движок получает реальный сохранённый импульс.

Позднее напечатанные формы, отсутствующие в выбранном снимке, во
время транзакции лишь паркуются: снимается коллизия/ввод/видимость,
но живой оригинальный Node остаётся до проверки постусловия.
При успешном коммите только эти будущие формы освобождаются;
при сбое созданные staging-формы выключаются и освобождаются,
прежние объекты возвращаются с их настоящими RID. Порядок
зарегистрированных сущностей берётся из фактической записи при
коммите и из живой транзакции при rollback. Проверяется реальная
поза, параметры, компоненты, форма коллизии, цвет, скорости,
владение и соответствующий паспорт преследования. До успешного
завершения история, часы и технический бюджет не объявляются
перемотанными. После коммита — прежнее правило отсечения будущего
и новой ветки: Эхо не может читать старый процессный свидетель
воссозданного тела.

Это ограниченное расширение, не глобальная кнопка. Совпадающий ID
с иным уже существующим процессным экземпляром пока отклоняется
(не выдумывать цепочку идентичности между ветками). Модульные формы,
авторские удалённые сущности, клоны, чужие адреса, активные
транзакции или изменённые новые подсистемы не реконструируются.
Для них обязательны отдельные реальные паспорта, полная staging-сцена
и сквозная проверка прежде, чем открывать пользовательский Time Button.

QA `world_restore_structural_3d.gd` (30/60 Гц): настоящий Catalog UI
без токенов, реальная печать и удаление через окно взлома палочки;
отсутствие лишней будущей формы после принятого коммита;
постусловие, намеренно отклонённое **только тестовым подклассом**,
после парковки сохраняет исходные RID, порядок и живой мир;
геометрически занятая историческая точка отвергается до реконструкции;
аналогичный тестовый сбой после действительного создания не оставляет
новой сущности; восстановление удалённой формы с тем же ID, другим RID,
действительным ранее записанным воздушным импульсом и дальнейшим
физическим подъёмом, HP, размером, цветом, временем и новой веткой.
Отдельно проверены неизменяемость выбора, техническое давление и
невозможность читать старую ветку Эха.

## Проверка часового запроса Кнопки времени (внутренний адаптер)

`restore_hour_core()` использует только существующую неизменяемую историю
и `restore_checkpoint`: ровно 60 секунд запрашиваемого мирового времени,
действительная запись не позже цели и с допуском до 1,5 секунды, как в F6
(канон `docs/design/TOOLS_AND_ARTIFACTS_RU.md` @ `ecd0804`). Никакого
вычисленного прошлого или смены только показаний часов. Запрос требует
выбранную и физически доступную Кнопку времени, завершённый тик и
поддерживаемый тихий endpoint. Если доступного снимка нет, отказ не
изменяет мир и историю. Только валидированный коммит отрезает будущее.
Это **внутренний проверяемый примитив**, пока не подключён к управлению:
все ограничения core выше и `restore_ready=false` остаются в силе.
QA `time_button_hour_core_3d.gd` проживает настоящий мировой час при
обычном 4× темпе Песочных часов, не присваивая `world_seconds` в тесте;
проверяет HP/массу/позицию той же RigidBody, фазу, техническое давление,
отказ при нехватке истории/паузе и повторный запрос после разветвления.

## Ленивые физические инструменты и история

Покупка/изобретение инструмента и создание его видимой модели — разные
события. В текущем прототипе `PhysicalArtifactCustody.physical_carried()`
считает известные инструменты без выделенной записи уже находящимися в
инвентаре; первое экипирование только материализует физический кэш.
При чтении тихого исторического снимка допустимо сохранить уже
существующий скрытый кэш такого обычного инструмента: он всё ещё
физически находится в инвентаре, родитель/метки/коллизия/заморозка
и идентичность проверяются. В проверенный план применяется его текущая
скрытая техническая поза, не мнимая историческая координата. Исходная
запись истории не меняется. Тот же RID и модель остаются в инвентаре;
активный исторический инструмент восстанавливается независимо.
Глобальный откат пока не подключён. Неизвестный/отсутствующий
исторический объект, неустойчивая или лежащая новая запись и особые
контракты (две палочки, дверь, покебол/Тамагочи) не разрешаются
по этому правилу. Общие guards и расширения состояния остаются.
`qa/world_restore_lazy_artifacts_3d.gd` проверяет реальный Tab/кольцо,
перенос на землю, атомарный отказ, E-подбор того же объекта, выбор
Кнопки времени, искусственный отказ postcondition только в тестовом
классе, rollback и повторное использование тех же моделей.
`LUNA_HOUR_LATE_TOOL=1 qa/time_button_hour_core_3d.gd` проверяет первый
выбор Кнопки времени только после действительно прожитого часа.

## Физические карманы, прежние личности (01.01)

Ограниченное атомарное ядро сохраняет распределение шести ячеек,
положение/ориентацию и нормализованный физический импульс лежащих
расходников, а также их действительную резервную опору. Восстанавливаются
именно те же уже зарегистрированные тела, модели и идентификаторы:
лежащий предмет может вернуться в исходную ячейку, а убранный — на
прежнюю пригодную мировую позицию. Перед применением проверяются
согласованность ячеек, фактическое родительство модели/коллайдер,
геометрия и пересечения всего плана; после — поза, импульс, режим
коллизии и владение. Rollback охватывает карманы вместе с остальным миром.
Снимки старого формата без записи модели и резервной опоры принимаются
только при неизменившейся соответствующей строке. Активный выбор,
перетаскивание, полёт подбора и употребление остаются запрещёнными
во время восстановления. Первый контракт отклонял изменение состава,
порций, рецепта, EDIBLE и уничтожение расходника; следующий срез
добавляет только действительный конечный расход порций, а не новый
объект или произвольное редактирование рецепта.
`qa/world_restore_pockets_3d.gd` проверяет штатный UI-перенос пончика
и зелья, E-подбор, прежние RID/модели, отказ изменения порций и
попытки восстановить съеденный предмет, физическое препятствие и
атомарный rollback на 30/60 Гц. Публичная Кнопка времени не включена.


## Укоренённые авторские клёны

Историческая запись сохраняет положение, установленный размер, остаток
пружины и оттенок двух реально укоренившихся клёнов. История не создаёт
нового дерева и не меняет утверждённые скульптуры. Для обеих форм
проверяются неизменные экземпляры CharacterBody3D, RID, модель и её
сетка, контур, капсула ствола и выпуклый объём выбора кроны. Состояние
повторно проверяется общим геометрическим планом MapleProfile вместе
с другими целевыми коллизиями; невозможная опора или физическое
препятствие отклоняют всю операцию до изменения мира.

Отдельные процессные свидетельства содержат идентичность и хеш
настоящего состояния. Только выбранная неизменяемая запись открывает
право изменить дерево; произвольная копия, даже с историческим флагом,
не может подменить положение, размер, цвет или идентичность. Повторная
проверка после применения и атомарный rollback сохраняют те же реальные
модели и тела; новая физическая походка начинает работу штатно после
нового E-взлома. Этот первый срез поддерживал только укоренившиеся
деревья; следующий расширяет его до подтверждённого наземного gait.
Портативное сохранение живого клёна в новой сцене остаётся отдельным
контрактом. Публичная полная Кнопка времени не открыта.


## Наземная походка живых клёнов

Историческая запись повторно использует паспорт переносимого движения:
тот же живой или укореняющийся клён на постоянной сухой физической
опоре, его фактическая скорость, размер и пружина, якорь и направление,
возраст, фазы gait, глаз/моргания и оттенок. Хеш записи и отдельное
свидетельство действительных Skeleton3D, Skin, скелетной сетки и лица
не разрешают подменить эти данные. Укоренённая форма сохраняет стабильную
идентичность исходного меша, а пробуждённая — дополнительно идентичность
своей уже имеющейся артикуляции. Никакая новая модель или скелет в
историческом восстановлении не создаётся.

Матрица реальных коллизий preflight и проверка опоры лучом необходимы
даже если движок ранее считал тело заземлённым. При возврате фазы поза
вычисляется без сдвига времени из сохранённых данных, та же физическая
скорость возвращается до следующего тика, штатный gait затем продолжается.
Переходы между укоренённой формой и пробуждённым наземным скелетом
используют прежние меш/skin и скрывают/показывают существующее лицо.
При отказе после применения rollback возвращает даже скрытые
трансформы глаз, позы костей, ноги, фазу, skin, свойства и явные
значения материалов. Воздушные/неопёртые формы, переходные кадры до
реального контакта и неподдержанные значения остаются отказом.
`qa/world_restore_living_maples_3d.gd` проверяет две настоящие
разные формы, обычный E, сравненные с реальным независимым кадром
кости/ноги/лицо и движение после восстановления, смену корней и
походки, запрет подделки и два направления rollback. Полная публичная
Кнопка времени по-прежнему не открыта.

## Обычный прыжок и падение Луны

Временной снимок теперь включает настоящий обычный полёт CharacterBody3D
над подтверждённой постоянной сухой геометрией региона. Сохраняются
положение и собственный импульс, размер точной капсулы, фазы подъёма,
падения и корпуса, локальные часы анимации, фактические кости и веки,
контактный gait и инерционные пружины волос/шляпы той же модели.
Отдельное настоящее процессное свидетельство связывает их с тем же
RID, моделью, скелетом, коллайдером и хешем самого состояния;
изменяемый снимок не позволяет выдумать положение, импульс или позу.
При переносе на историческую воздушную позицию проверяется точная
полноразмерная капсула вместе с остальными целевыми коллизиями.
Старый флаг CharacterBody3D.is_on_floor относится к прежней физической
позиции до очередного native sweep: при восстановлении воздушного
состояния единственная следующая реальная итерация не использует
этот старый флаг/прилипание к земле, а при возвращении к подлинной
опоре выполняется штатный физический floor snap. Дальше только
обычный move_and_slide, естественная гравитация и настоящее приземление.
При отказе возвращаются точная прежняя поза, импульс, часы и состояние
этого временного согласования, без имитации контакта.

Обычный профиль на диске по-прежнему требует настоящий grounded
CharacterBody в свежем физическом пространстве. Портальные/магические
прыжки, текущие переходы, специальные полёты, неподтверждённая или
временная опора в воздухе, невозможная геометрия и поддельные записи
отвергаются. `qa/world_restore_airborne_luna_3d.gd` проверяет настоящее
нажатие Space, реальные выборки подъёма/спуска, естественное продолжение
с обоих импульсов, настоящую физическую опору, сохранение той же модели,
отказ поддельного сырого снимка и независимого свидетеля, физическое
препятствие и rollback в обе стороны. Полная публичная Кнопка времени
не открывается.


## Конечное употребление физических расходников

F6 уменьшает PORTIONS при одном принятом употреблении, на последней
порции убирает предмет из рюкзака/реестра и скрывает физическое тело.
В 3D последняя реальная порция теперь также освобождает ячейку,
убирает иконку, отключает коллизию и взаимодействия; тот же нативный
RigidBody3D, модель и коллайдер временно остаются в закрытом реестре
истории. Не появляется второй предмет и не остаётся доступного
телу игрока, курсору или интерфейсу объекта. Предел 75 симуляционных
секунд и 96 скрытых тел; после него тело освобождается. Нативный RID
не восстанавливается путём создания нового тела. Исторический снимок,
где истёкший объект уже съеден, может оставить его отсутствующим, но
не может восстановить истёкшее тело в качестве живого предмета.

Неизменяемый снимок содержит действительные ячейки, остаток порций,
свойства, счётчик фактических употреблений и последнее употребление.
Отдельное процессное свидетельство подтверждает реальные тело/RID,
модель и коллайдер и хеш состояния. Для каждого предмета дополнительно
проверяются сумма оставшихся и действительно потраченных порций и
ревизия редактора; редактирование EDIBLE, количества или эффектов не
выдаётся за расход и не перематывается по этому контракту. Существующий
общий геометрический план валидирует настоящую физическую опору и
свободное место предмета, если он должен быть в мире. При возврате
до последней порции возвращается именно тот удержанный экземпляр,
при возврате после неё предмет остаётся отсутствующим. При отказе
rollback возвращает прежнее физическое владение, счётчики и скрытый
реестр, здоровье/доступные временные эффекты через прежний общий
контракт. Свечение потреблённого тела удаляется; если в настоящем
прошлом оно ещё присутствовало, существующая механика света
восстанавливает его на том же реально возвращённом предмете.

Активный укус/питьё, незавершённый бросок, изменение рецептов,
изученных формул, RNG, создание несуществовавшего предмета и
неподдержанные эффекты остаются отказом. Портативное сохранение
по-прежнему хранит только живые предметы и логический прогресс, не
скрытую историю или старые RID. QA
`world_restore_consumed_pockets_3d.gd` проверяет реальную обычную
редакцию двух порций, E-употребление, частичную и последнюю порции,
HEAL+REGEN, прошлое до/после, реальные RID/модели, отказ сырой
подделки и редакции количества, атомарный rollback.
`pocket_history_retention_3d.gd` подтверждает действительный ход
75 секунд и освобождение старого тела, не создавая его при возврате
к уже съеденному состоянию. Публичная полная Кнопка времени закрыта.

### Native laboratory birth
F6 `MeadowProfile.make` and restore include `recipes` and `brew_serial`. The in-world discovered recipe ledger and serial therefore rewind, not the player's memory. The 3D local random stream is restored exactly from independently witnessed immutable history as well. A completed actual laboratory brew marks the original native one-dose recipe. A discarded future birth must have that mark, matching effect profile, complete serial interval, ordinary revision and spend accounting. A pre-existing body is never recreated; a future body is parked hidden/noncolliding through atomic apply/rollback and freed only on successful branch commit. A later real brew may reuse the logical F6 serial but gets a fresh body/RID/model. Missing required births, modified recipe/portions, active mixing/flight and raw lifetime changes remain unsupported. Portable disk profiles retain their independent logical staging law. The public time direction remains gated.

### Ordinary Lake fauna birth
F6 `MeadowProfile` carries the real duplication-lake snapshot (ordinary copy serial, global/source cooldowns, clone serial) and physical entity registry. In-process 3D history binds the actual Lake-born body's instance/RID/model/collider and successful native birth receipt (parent instance, ordinal, global serial), with an independent witness for the serialized Lake rows, exact fauna count, serial, cooldowns and RNG. Surviving bodies retain original identity. Only the complete interval of genuine later, currently free and settled births may disappear. The native body is parked until postcondition commit, or restored on rollback; no missing historical ordinary copy is reconstructed. Subsequent real Lake action may repeat the logical ID with a fresh RID. A future life stored in the capsule or in a physical transition, active birth egress, missing body or invalid provenance/witness remains unsupported. Portable staging remains independent. No public `TIME_DIRECTION` is enabled.

Completed ordinary Lake fauna must leave water on actual supported geometry before becoming a quiet historical subject. The egress planner samples native floor and capsule-clear segments, retries a bounded route when blocked, and applies only bounded physical force. A held/attached/controller-intercepted wet copy is sterile and not autonomously steered. Genuine stow finishes the birth approach (F6 `_birth_approach` excludes stowed), preventing a stale wet-route lease; no fake quiet checkpoint for an active underwater route. Birth receipt, completed history and native identities are unchanged.

### Catalog encounters and ordinary print authority
F6 `MeadowProfile` restores `encounters`, `summon_serial` and `summon_id`; the simulation's discovered forms rewind, not the human player's memory. 3D retains its existing global fauna serial and last-printed-ID semantics. Each actual first visible, in-reach encounter records the source native instance/RID and world stamp, with a separate immutable witness tying known forms, observation receipts, real printed body/model/collider/RIDs, rows, serial and last ID. Only immutable history may discard a later genuine ordinary print with a native birth receipt or perform the already supported logical reconstruction of a genuinely observed, missing ordinary print. Common bodies retain their original native identity. Restoring a prior encounter removes only actual later discoveries, and rollback returns the prior known ledger, native print and serial. Raw roster/knowledge/serial changes and fabricated receipts fail; portable disk staging remains a separate logical contract and resets process-only discovery receipts. Active printing, module-bearing structural change and unsupported custody remain gated. Public `TIME_DIRECTION` remains disabled.

### Finite Scanner module custody (same native ordinary carriers)

F6 `MeadowProfile` validates token uniqueness across the actual component collections and restores fractional regeneration state with the profile. The 3D pilot has exactly one authored `MEADOWS_AXOLOTL_REGENERATION` token: the real Scanner transfers the same logical token between an existing entity and the finite bank. Process-local seed/transfer receipts bind the current token custody to the actual bank instance or native body/RID/model/collider; immutable history separately hashes the receipt, authoritative ability sets, bank and heal phases. A quiet historical checkpoint may move that one token back among existing physically identical bodies or bank and restore its true fractional phase, but can neither create a token nor grant a new ability. The whole restore, including custody and health, rolls back synchronously before discarding any future record. Raw custody/phase changes, forged witnesses, a mismatched native carrier, generated/missing-birth module carrier, and active Stamp slot/leases or unsupported physical custody remain refused. Logical disk staging stays independent and establishes a fresh process receipt after its own validated token conservation. Public `TIME_DIRECTION` remains disabled. Native QA repeats actual Scanner drag donor→bank→recipient, restores the same recipient and fractional heal, refuses duplicates/forged traits, tests fault rollback, rewinds bank and donor, and performs genuine repeat transfer.

### Real module-bearing Catalog birth (bounded backward discard)

The actual F6 Catalog installs selected finite instances as part of materializing a new creature. A successful native 3D Catalog print with explicit selected `MEADOWS_AXOLOTL_REGENERATION` now records the birth receipt from the actual bank transaction, print serial/body/RID/model/collider and custody revision. Only a historical checkpoint strictly before this genuine physical birth, with both Catalog and module witnesses, may discard that later print, whether it still carries the token or has genuinely returned it through Scanner. The original native future body is parked; its committed ability slot is cleared before the module is assigned to the sampled bank or earlier surviving native holder. Rollback reuses the actual parked body and restores its previous ability/phase; success frees it without retaining a duplicate. The same-body post-birth checkpoint preserves exact native identity and fractional regeneration. Actual repeat print reuses the restored logical serial with a fresh native body, not the freed old RID. A fake ordinary print with a later injected module, missing/wrong birth receipt, capsule/transit custody, active effects, arbitrary raw roster/token changes, and recreation of missing module-bearing bodies remain refused.

F6's ordinary editor Delete unregisters and frees a creature without returning the module to the bank. Its profile validates token uniqueness, not compulsory existence. This bounded slice does **not** invent a bank refund or synthesize the deleted token; restoring a genuinely destroyed token from a witnessed destruction lifetime is a separate contract. Current one-live-token 3D history remains deliberately gated after such destruction. Stamp leases/reservations and public `TIME_DIRECTION` remain off.

### Actual ordinary Delete of a real module-bearing Catalog carrier

This extends the previous birth-only bound for exactly the ordinary, unstowed, authenticated Catalog carrier of the single canonical regeneration token. F6's genuine editor Delete destroys the token; no bank reimbursement. A successful native 3D E/editor Delete removes the creature from the live roster, clears its actual ability record and phase, disables all rendering/physics/processing, and retains at most one exact former body/RID/model/collider for 75 simulation seconds. The distinct destruction receipt binds its real Catalog birth, former custody revision, native identities and deletion world stamp. The ordinary forward world has **zero** live tokens, no carrier, and an empty bank; absent checkpoints are valid and remain absent. Other ordinary deletions retain their unchanged immediate free behavior.

A genuine immutable historical checkpoint before Delete may revive this same retained native body (not a synthetic/reconstructed RID) with its sampled native state, actual token and fractional regeneration, or return the witnessed destroyed token to its earlier bank/holder if the checkpoint predates that genuine animal's birth. The separately validated geometry, ordinary custody, Catalog and module witnesses all must succeed. Fault rollback restores zero live tokens, the exact hidden native body and its sampled destruction-state payload. Actual expiry frees the single hidden native body; even a genuine obsolete witness cannot reconstruct it or fabricate a token, while later absent state remains valid. No resurrection from a raw record, forged receipt, wrong holder, blocked pose, active lease, missing native body, or arbitrary authoring/unsupported deletion. Portable profiles after token destruction remain a separate unsupported staging contract. Stamp reservations/leases and public TIME_DIRECTION remain gated.

### Portable logical absence after genuine Catalog module Delete

The previous native destruction lifetime remains process-local. The portable profile adapter now accepts the genuine zero-live-token state with a checksum-bound logical destruction certificate from the actual retained or expired native Delete. A fresh isolated stage validates the absent real Catalog logical ID/species/serial, discovered form, later print serial, sampled destruction time/revision, original donor schema and zero custody/phase/Stamp everywhere before consuming its own initial seed. The disk certificate contains no native identity or tombstone. On successful reload the stage establishes only a logical DESTROYED receipt and clears its fresh seed-era history; absent history in the new process works, but no retained native deletion lifetime or pre-save resurrection is imported. Scanner and Catalog cannot mint the destroyed token. Old profiles without this certificate still require the one canonical token. The certificate is a deterministic integrity digest plus semantic staging validation, not a secret-key signature. Actual source save leaves the source's native history intact, including a real rewind before Delete, and actual expired source saves also work.
