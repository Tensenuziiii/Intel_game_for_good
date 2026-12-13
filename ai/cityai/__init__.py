"""The real AI service for the city game (contract v1, see contracts/API.md).

Modules:
    settings     where every tunable comes from (defaults, ai/settings.json, env, CLI)
    levels       loads content/levels/*.json (reloads when Hitesh edits a file)
    rules        scoring: plain code, never the language model
    llm          OpenVINO GenAI wrapper: background load, hard timeouts, measured speed
    npc          citizen dialogue: prompt, post-checks, scripted fallback
    feedback     the advisor's paragraph after a plan is scored
    scenario     seeded event timings
    telemetry    measured numbers only, plus the "offline" check
    textcheck    small keyword helpers shared by npc, feedback and the validator
    playtest_log optional local log of plays, for docs/playtest_sheet.md
    winproc      Windows Job Object and parent-process watching
"""
