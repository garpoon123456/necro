# Stack — research (2026-11-29)
Game: 2D пиксель-арт рогалик-стратегия с автобоем, сотни юнитов на поле сверху (3/4), свечение
(аддитив + слой затемнения), ПК (Steam или itch.io), мышь. Машина пользователя: Windows 11, GTX 1050 Ti,
установлены только .NET SDK и Python; Godot, Unity, Node не установлены.

## Findings
- Godot 4.7.2 stable — 2026-08-18, текущая стабильная на странице загрузки; есть .NET-сборка.
  4.8 в бете (beta 4 — 2026-11-18, один источник), стабильной 4.8 нет → берём 4.7.2.
- Godot 2D для орды: MultiMesh/MultiMeshInstance2D рисует тысячи экземпляров за один вызов;
  документация: «для нескольких тысяч GDScript достаточно», дальше — GDExtension C++.
  Бенчмарк на форуме (4.2): сетка 64×64 спрайтов ~250 fps на Sprite2D, ~270 на RenderingServer.
  Вывод: 300–1000 юнитов реально на GDScript, если отрисовка пакетная, а симуляция без поиска пути
  (сетка соседей, простое отталкивание). UNVERIFIED на GTX 1050 Ti — проверим в первом зале (M01).
- Godot + агент: сцены и ресурсы текстовые (.tscn/.tres/.gd), экспорт и тесты из CLI, GUT 9 для
  Godot 4 headless (`-s addons/gut/gut_cmdln.gd`). Кадры требуют окна (headless не рендерит) —
  на Windows окно есть, значит CAPTURE работает.
- Godot MCP: coding-solo/godot-mcp (`claude mcp add godot -- npx @coding-solo/godot-mcp`,
  Godot 4.4+), есть ещё tomyud1/godot-mcp (плагин + WebSocket). Нужен Node.js — поставим в фазе 4.
- Godot: лицензия MIT, без отчислений, без аккаунта; экспорт Windows/Linux/macOS из одного проекта.
- Unity 6.3 LTS — текущая LTS (поддержка до декабря 2027), 6.7 LTS анонсирована, даты нет.
  Нужны Unity Hub, вход в аккаунт и лицензия Personal (человек); сцены — YAML с GUID, правятся
  через редактор; для огромных армий есть DOTS/ECS. Порог дохода Personal — UNVERIFIED.
- Web: PixiJS v8.20.0 (2026-08-20, упор на WebGPU), Phaser 4.2.1 (2026-07-09; 4.0 вышла 2026-04-10).
  Pixi рисует тысячи спрайтов; на ПК/Steam — через Electron или Tauri (лишний слой упаковки).
  Агент видит игру целиком через Playwright; нужен Node.js.
- Похожие игры: Brotato (Godot 3) и Halls of Torment (Godot) — орды на Godot — UNVERIFIED в этой
  сессии; Godot-автобатлеры на itch.io: Siege Keep, Hellgate Defenders (Godot 4).
- Steam: взнос Steam Direct за игру и ожидание перед релизом — уточнить в фазе 10 (UNVERIFIED).

## What this changes
- Рекомендация — Godot 4.7.2 + GDScript: 2D, ПК, всё текстом, ничего не нужно от пользователя,
  матрица скилла для «стратегия, ПК, 2D» указывает Godot.
- Риск «сотни юнитов» закрываем архитектурой: пакетная отрисовка (MultiMesh или один _draw),
  данные юнитов в массивах, сетка соседей. Если в зале M01 не хватит fps — горячий цикл в C# (.NET-сборка)
  или GDExtension.
- Unity честно показать: в плане проекта упоминалось «продолжаем с Unity»; плюс DOTS, минус логин,
  лицензия и редактирование через редактор.
- Web (Pixi) — запасной вариант: удобнее всего агенту и для ссылки на плейтест, но Steam через Electron.

## Sources
- https://godotengine.org/download/windows/ (2026-11-29: 4.7.2, 18 August 2026)
- https://gamedev.net/news/5172-godot-engine-472-stable-released/
- https://www.linuxcompatible.org/story/godot-48-beta-4-released-as-likely-final-beta-before-stable-launch/
- https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
- https://forum.godotengine.org/t/2d-rendering-performance/45719
- https://mcpservers.org/servers/Coding-Solo/godot-mcp ; https://github.com/tomyud1/godot-mcp
- https://tessl.io/registry/testland/godot-gut-tests (GUT 9 CLI, сторонний источник)
- https://unity.com/releases/unity-6-releases ; https://unity.com/en/releases/unity-6/support
- https://gamedev.net/news/5221-pixijs-v8200-released/ ; https://phaser.io/download/stable
- https://siege-keep.itch.io/siege-keep ; https://grindforgegamestudio.itch.io/hellgate-defenders
