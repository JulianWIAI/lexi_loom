"""Category definitions and topic-to-category mapping for the pipeline.

Defines the curated categories used by the pipeline and provides two mapping
functions:
  - map_topics(): maps Wiktextract senses[].topics strings (plain text)
  - map_wikt_categories(): maps senses[].categories[].name strings (structured)

Both functions return deduplicated category keys in sort_order order.  Callers
should call map_wikt_categories() first (more reliable structured source) then
fall back to map_topics() when categories yield nothing.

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
    {"key": "food",        "sort_order": 1,  "icon": "restaurant",         "name_en": "Food & Drink"},
    {"key": "fruits",      "sort_order": 2,  "icon": "nutrition",          "name_en": "Fruits"},
    {"key": "vegetables",  "sort_order": 3,  "icon": "eco",                "name_en": "Vegetables"},
    {"key": "family",      "sort_order": 4,  "icon": "family_restroom",    "name_en": "Family"},
    {"key": "body",        "sort_order": 5,  "icon": "accessibility_new",  "name_en": "Body"},
    {"key": "travel",      "sort_order": 6,  "icon": "flight",             "name_en": "Travel & Transport"},
    {"key": "time",        "sort_order": 7,  "icon": "schedule",           "name_en": "Time & Calendar"},
    {"key": "numbers",     "sort_order": 8,  "icon": "pin",                "name_en": "Numbers & Math"},
    {"key": "colors",      "sort_order": 9,  "icon": "palette",            "name_en": "Colors"},
    {"key": "animals",     "sort_order": 10, "icon": "pets",               "name_en": "Animals"},
    {"key": "home",        "sort_order": 11, "icon": "home",               "name_en": "Home & Furniture"},
    {"key": "work",        "sort_order": 12, "icon": "work",               "name_en": "Work & Business"},
    {"key": "health",      "sort_order": 13, "icon": "local_hospital",     "name_en": "Health & Medicine"},
    {"key": "nature",      "sort_order": 14, "icon": "park",               "name_en": "Nature & Weather"},
    {"key": "clothing",    "sort_order": 15, "icon": "checkroom",          "name_en": "Clothing & Fashion"},
    {"key": "emotions",    "sort_order": 16, "icon": "sentiment_satisfied","name_en": "Emotions & Mind"},
    {"key": "greetings",   "sort_order": 17, "icon": "waving_hand",        "name_en": "Greetings & Phrases"},
    {"key": "language",    "sort_order": 18, "icon": "translate",          "name_en": "Language & Grammar"},
]

# ---------------------------------------------------------------------------
# Keyword-to-category mapping for senses[].topics (plain strings).
# Keys are lowercased Wiktextract topic strings (or substrings thereof).
# A topic matches a category if any keyword in the topic is in this map.
# ---------------------------------------------------------------------------

_TOPIC_MAP: dict[str, str] = {
    # food (generic — not fruits/vegetables, which have their own categories)
    "food":        "food",
    "cooking":     "food",
    "cuisine":     "food",
    "beverages":   "food",
    "drink":       "food",
    "drinks":      "food",
    "beer":        "food",
    "wine":        "food",
    # fruits
    "fruit":       "fruits",
    "fruits":      "fruits",
    # vegetables
    "vegetable":   "vegetables",
    "vegetables":  "vegetables",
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
    # greetings
    "greetings":   "greetings",
    "greeting":    "greetings",
    "phrases":     "greetings",
    "salutation":  "greetings",
    # language
    "linguistics": "language",
    "grammar":     "language",
    "language":    "language",
    "phonology":   "language",
}

# ---------------------------------------------------------------------------
# Wiktextract senses[].categories[].name → category key mapping.
#
# The name field looks like "en:Food and drink", "en:Family", "en:Fruits" etc.
# We normalize to lowercase, strip the leading language prefix (e.g. "en:"),
# and look up the result in this dict.  Partial-substring matching is NOT
# applied here — exact post-prefix matches only — so noisy topic keys that
# accidentally contain common words (e.g. "work" in "Network") are blocked.
# ---------------------------------------------------------------------------

_WIKT_CATEGORY_MAP: dict[str, str] = {
    # food
    "food and drink":          "food",
    "food":                    "food",
    "foods":                   "food",
    "cooking":                 "food",
    "cuisine":                 "food",
    "beverages":               "food",
    "alcoholic beverages":     "food",
    "drinks":                  "food",
    "beer":                    "food",
    "wine":                    "food",
    "cheeses":                 "food",
    "bread":                   "food",
    "meats":                   "food",
    "fish":                    "food",   # culinary fish; zoological mapped via animals
    "dairy":                   "food",
    "condiments":              "food",
    "herbs":                   "food",
    "spices":                  "food",
    "nuts":                    "food",
    "cereals":                 "food",
    "grains":                  "food",
    "baked goods":             "food",
    "desserts":                "food",
    "sweets":                  "food",
    "candy":                   "food",
    "snacks":                  "food",
    "meals":                   "food",
    "kitchen":                 "food",
    # fruits (separate category) — includes specific fruit type names
    "fruits":                  "fruits",
    "fruit":                   "fruits",
    "berries":                 "fruits",
    "citrus":                  "fruits",
    "citrus fruits":           "fruits",
    "tropical fruits":         "fruits",
    "stone fruits":            "fruits",
    "melons":                  "fruits",
    # Specific fruit-type Wiktionary categories (e.g. "en:Apples").
    "apples":                  "fruits",
    "oranges":                 "fruits",
    "bananas":                 "fruits",
    "grapes":                  "fruits",
    "strawberries":            "fruits",
    "lemons":                  "fruits",
    "peaches":                 "fruits",
    "cherries":                "fruits",
    "mangoes":                 "fruits",
    "pears":                   "fruits",
    "plums":                   "fruits",
    "pineapples":              "fruits",
    "watermelons":             "fruits",
    # vegetables (separate category) — includes specific vegetable type names
    "vegetables":              "vegetables",
    "vegetable":               "vegetables",
    "root vegetables":         "vegetables",
    "leafy vegetables":        "vegetables",
    "legumes":                 "vegetables",
    "beans":                   "vegetables",
    "gourds":                  "vegetables",
    "brassicas":               "vegetables",
    "fungi":                   "vegetables",   # culinary fungi/mushrooms
    "mushrooms":               "vegetables",
    # Specific vegetable-type Wiktionary categories.
    "carrots":                 "vegetables",
    "potatoes":                "vegetables",
    "tomatoes":                "vegetables",
    "onions":                  "vegetables",
    "garlic":                  "vegetables",
    "lettuces":                "vegetables",
    "cabbages":                "vegetables",
    "cucumbers":               "vegetables",
    "peppers":                 "vegetables",
    "spinach":                 "vegetables",
    # family
    "family":                  "family",
    "family relationships":    "family",
    "family members":          "family",
    "kinship":                 "family",
    "relatives":               "family",
    "parents":                 "family",
    "children":                "family",
    "marriage":                "family",
    "weddings":                "family",
    # body
    "body parts":              "body",
    "body":                    "body",
    "anatomy":                 "body",
    "human body":              "body",
    "organs":                  "body",
    "face":                    "body",
    "senses":                  "body",
    "hair":                    "body",
    "skin":                    "body",
    # travel & transport
    "travel":                  "travel",
    "transport":               "travel",
    "transportation":          "travel",
    "vehicles":                "travel",
    "automobiles":             "travel",
    "cars":                    "travel",
    "trains":                  "travel",
    "aviation":                "travel",
    "aircraft":                "travel",
    "ships":                   "travel",
    "nautical":                "travel",
    "roads":                   "travel",
    "navigation":              "travel",
    # time & calendar
    "time":                    "time",
    "calendar":                "time",
    "days of the week":        "time",
    "months":                  "time",
    "seasons":                 "time",
    "holidays":                "time",
    "clocks":                  "time",
    # numbers & math
    "numbers":                 "numbers",
    "number":                  "numbers",
    "mathematics":             "numbers",
    "math":                    "numbers",
    "arithmetic":              "numbers",
    "geometry":                "numbers",
    "counting":                "numbers",
    "fractions":               "numbers",
    # colors
    "colors":                  "colors",
    "colours":                 "colors",
    "color":                   "colors",
    "colour":                  "colors",
    # animals
    "animals":                 "animals",
    "animal":                  "animals",
    "zoology":                 "animals",
    "mammals":                 "animals",
    "birds":                   "animals",
    "reptiles":                "animals",
    "amphibians":              "animals",
    "insects":                 "animals",
    "arthropods":              "animals",
    "fish":                    "animals",   # note: also mapped to food above
    "fishes":                  "animals",
    "dogs":                    "animals",
    "cats":                    "animals",
    "horses":                  "animals",
    "invertebrates":           "animals",
    "arachnids":               "animals",
    # home & furniture
    "home":                    "home",
    "furniture":               "home",
    "household":               "home",
    "housing":                 "home",
    "architecture":            "home",
    "buildings":               "home",
    "rooms":                   "home",
    "kitchen equipment":       "home",
    "appliances":              "home",
    # work & business
    "work":                    "work",
    "employment":              "work",
    "business":                "work",
    "finance":                 "work",
    "economics":               "work",
    "commerce":                "work",
    "industry":                "work",
    "law":                     "work",
    "legal":                   "work",
    "trade":                   "work",
    "occupations":             "work",
    "professions":             "work",
    "tools":                   "work",
    # health & medicine
    "medicine":                "health",
    "health":                  "health",
    "diseases":                "health",
    "disease":                 "health",
    "medical":                 "health",
    "pharmacy":                "health",
    "symptoms":                "health",
    "surgery":                 "health",
    "dentistry":               "health",
    # nature & weather
    "nature":                  "nature",
    "weather":                 "nature",
    "plants":                  "nature",
    "plant":                   "nature",
    "geography":               "nature",
    "geology":                 "nature",
    "environment":             "nature",
    "botany":                  "nature",
    "trees":                   "nature",
    "flowers":                 "nature",
    "rivers":                  "nature",
    "mountains":               "nature",
    "climate":                 "nature",
    "astronomy":               "nature",
    "space":                   "nature",
    # clothing & fashion
    "clothing":                "clothing",
    "clothes":                 "clothing",
    "fashion":                 "clothing",
    "accessories":             "clothing",
    "footwear":                "clothing",
    "textiles":                "clothing",
    "fabrics":                 "clothing",
    # emotions & mind
    "emotions":                "emotions",
    "emotion":                 "emotions",
    "psychology":              "emotions",
    "feelings":                "emotions",
    "mental health":           "emotions",
    "personality":             "emotions",
    # greetings & phrases
    "greetings":               "greetings",
    "salutations":             "greetings",
    "phrases":                 "greetings",
    "expressions":             "greetings",
    "interjections":           "greetings",
    # language & grammar
    "linguistics":             "language",
    "grammar":                 "language",
    "language":                "language",
    "phonology":               "language",
    "writing":                 "language",
    "alphabets":               "language",
    "punctuation":             "language",
}

# Categories expected to have a small share of total concepts.
# If any category's concept count exceeds this fraction of all concepts, the
# validate step logs a warning.  "work" and "nature" tend to be large; the
# others should be well below 4%.
CATEGORY_SIZE_LIMIT: float = 0.04  # 4%


def map_topics(topics: list[str]) -> list[str]:
    """Map a list of Wiktextract topic strings to matching category keys.

    Each topic string is lowercased and checked against the keyword table.
    The function returns deduplicated category keys in sort_order order.
    Returns an empty list if no topics match any known category.

    Topics are noisy (e.g. "work" can appear on any usage note), so this
    function uses substring matching across individual words.  Prefer
    map_wikt_categories() when senses[].categories is available.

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


def map_wikt_categories(names: list[str]) -> list[str]:
    """Map Wiktextract senses[].categories[].name values to category keys.

    Each name looks like "en:Food and drink" or "fr:Famille".  This function
    strips the leading language prefix (e.g. "en:"), lowercases the remainder,
    and performs an EXACT lookup in _WIKT_CATEGORY_MAP — no word-splitting.
    Exact matching avoids the false-positive risk of topic keyword matching
    (e.g. "work" appearing in "Network" or "Teamwork").

    Args:
        names: List of raw category name strings from senses[].categories, e.g.
               ["en:Food and drink", "en:Fruits"].

    Returns:
        List of zero or more category key strings in sort_order order,
        deduplicated across all input names.
    """
    matched: set[str] = set()
    for name in names:
        # Strip language prefix ("en:", "fr:", etc.) and normalize to lowercase.
        if ':' in name:
            _, _, rest = name.partition(':')
            normalized = rest.lower().strip()
        else:
            normalized = name.lower().strip()

        if normalized in _WIKT_CATEGORY_MAP:
            matched.add(_WIKT_CATEGORY_MAP[normalized])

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
