"""Prompts and JSON schema used by the classify_issue Edge Function.

Kept in Python so we can also call Ollama directly from scripts / notebooks
(the Edge Function has its own inline copy in TypeScript).
"""

CATEGORY_SLUGS = [
    "pothole", "road_damage", "water_leak", "no_water",
    "streetlight", "power_outage", "garbage", "open_dump",
    "drainage", "flooding", "tree_fallen", "stray_animal", "other",
]

CLASSIFY_USER_PROMPT = (
    "Classify this civic-issue photo. Respond with the JSON object described in "
    "the system prompt and nothing else."
)
