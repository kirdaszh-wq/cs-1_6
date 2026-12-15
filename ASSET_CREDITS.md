# ASSET CREDITS

## Сторонние модели (добавлены сообществом)

### Персонажи — "Free Scene"
- Файл: `assets/models/characters/free_scene.glb`
- Источник: пользовательский пак rigged-персонажей "FREE scene" (Sketchfab).
- Два скелетных персонажа (вариант A — шапка/обычная одежда, вариант B — шлем),
  используются как модели бойцов команд 0 и 1
  (`scripts/player/humanoid_model_glb.gd`). Анимации процедурные.
- Лицензия: **не подтверждена** — модель предоставлена владельцем проекта
  для личного использования. Проверьте лицензию на странице источника
  перед любым публичным распространением игры.

### Карта — "Factory" (автор VielaMoonBeam)
- Файл: `assets/maps/street_scene/factory.glb` (конвертирован из
  `VielaMoonBeam_usdz.usdz`, Sketchfab).
- Источник: Sketchfab, модель "Factory" пользователя VielaMoonBeam.
- Используется как карта FACTORY STREET (`scenes/maps/map_street.tscn`).
  Конвертация USDZ → GLB, исправление ориентации оси Y и коллайдеры
  выполнены инструментами проекта.
- Лицензия: **не подтверждена** — см. примечание выше.

### Оружие — "Polygonal Modern Weapons"
- Файлы: `assets/models/weapons/*.fbx` + `atlass_1_diffuse.png`
  (rifle_1, pistol_1, submachine_gun_1, shotgun_1, machine_gun_2, knive_1).
- Источник: пак "Polygonal Modern Weapons Asset Package" (Sketchfab/ITБ).
- Используются как view-model игрока и модели оружия ботов.
- Лицензия: **не подтверждена** — см. примечание выше.

## Процедурные материалы и текстуры

Все текстуры (кирпич, бетон, асфальт, металл, дерево, песок, штукатурка,
ржавчина, плитка, камень) **сгенерированы процедурно** во время выполнения
игры скриптом `scripts/systems/procedural_textures.gd` (albedo + normal +
roughness). Это оригинальные материалы, созданные специально для CLASSIC
STRIKE; карты DESERT TOWN, INDUSTRIAL и OLD DISTRICT целиком построены из
них (`scripts/maps/map_desert.gd`, `map_industrial.gd`, `map_olddistrict.gd`).

## Звук и музыка

Все звуки (шаги по разным поверхностям, выстрелы, интерфейс, захват,
доставка, эмбиент) и музыкальные треки синтезируются при запуске скриптом
`scripts/systems/procedural_sounds.gd` (16-битный PCM). Оригинальная работа.

## Шрифты

Используется встроенный шрифт Godot Engine (лицензия Godot Engine,
MIT License — https://godotengine.org/license).

## Иконка

`icon.svg` — оригинальная графика проекта.

## Движок

- Godot Engine 4.3 — MIT License — https://github.com/godotengine/godot
