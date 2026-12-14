# Тесты

## `tests/cli` — автономные тесты правил

Каждый `*.luau` подключает чистые модули правил из `src/` и проверяет их обычным Luau CLI, без Roblox Studio:
экономика и уровни, такси, бизнес, штрафы и светофоры, посадка в транспорт, локализация, раскладка HUD и др.

```bash
for spec in tests/cli/*.luau; do luau "$spec"; done
python3 tests/cli/check_news_payroll.py "$(command -v luau)"
python3 tests/cli/check_localization.py
python3 tests/cli/check_driving_touch_targets.py
```

Всё это входит в `scripts/check.sh` и CI.

## `tests/studio` — стенды для Roblox Studio

Сценарии, которым нужен движок: физика транспорта, сохранения через `MemoryAdapter`
(lease, повторы операций, обрыв во время покупки), двухклиентские проверки такси, UI-галереи.
Они не входят в обычную сборку и запускаются вручную в Studio.
