"""Category definitions and topic-to-category mapping for Phase 0.

Defines the 15 curated categories used in the first pipeline run and provides
a function to map Wiktextract topic strings onto those category keys.

In Phase 2 this will be expanded to ~30 categories with multi-language names.
For Phase 0, only English category names are needed (the app does not display
categories until Phase 1/2).

Architecture position: imported by build_base.py (to populate the category and
category_name tables) and by build_pack.py (to populate concept_category rows).
"""

from __future__ import annotations


# ---------------------------------------------------------------------------
# Category definitions
# Each dict has: key (stable identifier), sort_order, icon (Material icon name),
# and name_en (English display name).
# ---------------------------------------------------------------------------

CATEGORIES: list[dict] = [
    {"key": "food",      "sort_order": 1,  "icon": "restaurant",        "name_en": "Food & Drink"},
    {"key": "family",    "sort_order": 2,  "icon": "family_restroom",   "name_en": "Family"},
    {"key": "body",      "sort_order": 3,  "icon": "accessibility_new", "name_en": "Body"},
    {"key": "travel",    "sort_order": 4,  "icon": "flight",            "name_en": "Travel & Transport"},
    {"key": "time",      "sort_order": 5,  "icon": "schedule",          "name_en": "Time & Calendar"},
    {"key": "numbers",   "sort_order": 6,  "icon": "pin",               "name_en": "Numbers & Math"},
    {"key": "colors",    "sort_order": 7,  "icon": "palette",           "name_en": "Colors"},
    {"key": "animals",   "sort_order": 8,  "icon": "pets",              "name_en": "Animals"},
    {"key": "home",      "sort_order": 9,  "icon": "home",              "name_en": "Home & Furniture"},
    {"key": "work",      "sort_order": 10, "icon": "work",              "name_en": "Work & Business"},
    {"key": "health",    "sort_order": 11, "icon": "local_hospital",    "name_en": "Health & Medicine"},
    {"key": "nature",    "sort_order": 12, "icon": "park",              "name_en": "Nature & Weather"},
    {"key": "clothing",  "sort_order": 13, "icon": "checkroom",         "name_en": "Clothing & Fashion"},
    {"key": "emotions",  "sort_order": 14, "icon": "sentiment_satisfied","name_en": "Emotions & Mind"},
    {"key": "language",  "sort_order": 15, "icon": "translate",         "name_en": "Language & Grammar"},
]

# ---------------------------------------------------------------------------
# Keyword-to-category mapping table.
# Keys are lowercased Wiktextract topic strings (or substrings thereof).
# Values are category keys from CATEGORIES above.
# A topic matches a category if any keyword in the topic is in this map.
# ---------------------------------------------------------------------------

_TOPIC_MAP: dict[str, str] = {
    # food
    "food":        "food",
    "cooking":     "food",
    "cuisine":     "food",
    "beverages":   "food",
    "drink":       "food",
    "drinks":      "food",
    "beer":        "food",
    "wine":        "food",
    "fruit":       "food",
    "vegetable":   "food",
    "vegetables":  "food",
    # family
    "family":      "family",
    "kinship":     "family",
    "relatives":   "family",
    # body
    "anatomy":     "body",
    "body":        "body",
    # travel
    "travel":      "travel",
    "transport":   "travel",
    "vehicles":    "travel",
    "vehicle":     "travel",
    "aviation":    "travel",
    "nautical":    "travel",
    "roads":       "travel",
    # time
    "time":        "time",
    "calendar":    "time",
    "date":        "time",
    # numbers
    "numbers":     "numbers",
    "number":      "numbers",
    "mathematics": "numbers",
    "math":        "numbers",
    # colors
    "colors":      "colors",
    "colour":      "colors",
    "colours":     "colors",
    "color":       "colors",
    # animals
    "animals":     "animals",
    "animal":      "animals",
    "zoology":     "animals",
    "mammals":     "animals",
    "birds":       "animals",
    "fish":        "animals",
    "insects":     "animals",
    # home
    "home":        "home",
    "furniture":   "home",
    "household":   "home",
    "housing":     "home",
    "architecture":"home",
    # work
    "work":        "work",
    "employment":  "work",
    "business":    "work",
    "finance":     "work",
    "economics":   "work",
    "commerce":    "work",
    "industry":    "work",
    "law":         "work",
    # health
    "medicine":    "health",
    "health":      "health",
    "disease":     "health",
    "medical":     "health",
    "pharmacy":    "health",
    "illness":     "health",
    # nature
    "nature":      "nature",
    "weather":     "nature",
    "plants":      "nature",
    "plant":       "nature",
    "geography":   "nature",
    "geology":     "nature",
    "environment": "nature",
    "botany":      "nature",
    # clothing
    "clothing":    "clothing",
    "fashion":     "clothing",
    "clothes":     "clothing",
    "textile":     "clothing",
    # emotions
    "emotions":    "emotions",
    "emotion":     "emotions",
    "psychology":  "emotions",
    "feelings":    "emotions",
    # language
    "linguistics": "language",
    "grammar":     "language",
    "language":    "language",
    "phonology":   "language",
}


def map_topics(topics: list[str]) -> list[str]:
    """Map a list of Wiktextract topic strings to matching category keys.

    Each topic string is lowercased and checked against the keyword table.
    The function returns deduplicated category keys in sort_order order.
    Returns an empty list if no topics match any known category.

    Args:
        topics: List of raw topic strings from a Wiktextract sense, e.g.
                ["finance", "business"] or ["anatomy", "medicine"].

    Returns:
        List of zero or more category key strings, e.g. ["work", "health"].
    """
    matched: set[str] = set()
    for topic in topics:
        # Topics may be multi-word; split and check each token as well as the whole.
        normalized = topic.lower().strip()
        # Check the full topic string first.
        if normalized in _TOPIC_MAP:
            matched.add(_TOPIC_MAP[normalized])
        # Also check each individual word within the topic (e.g. "food and drink").
        for word in normalized.split():
            if word in _TOPIC_MAP:
                matched.add(_TOPIC_MAP[word])
    # Return in sort_order so insertion order into the DB is deterministic.
    sort_key = {cat["key"]: cat["sort_order"] for cat in CATEGORIES}
    return sorted(matched, key=lambda k: sort_key.get(k, 999))


def get_all_categories() -> list[dict]:
    """Return the full list of category definition dicts.

    Each dict has keys: key, sort_order, icon, name_en.
    Used by build_base.py to populate the category and category_name tables.

    Returns:
        List of category definition dicts in sort_order order.
    """
    return list(CATEGORIES)
