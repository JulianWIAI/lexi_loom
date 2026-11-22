"""WordNet-based category assignment for the data pipeline.

Provides get_wordnet_category(word, pos) which assigns an app category key
to an English headword using two complementary strategies:

  1. Curated word lists: hand-verified frozensets for categories that WordNet
     lexnames or hypernyms cannot cover precisely (fruits, vegetables, clothing,
     home, health, colors, family, greetings, supplemental food words).
  2. WordNet hypernym traversal: BFS over the full hypernym closure of the
     most frequent synset, checking against a table of anchor synsets
     (animal.n.01, body_part.n.01, edible_fruit.n.01, clothing.n.01, etc.).
  3. WordNet lexname fallback: maps lexicographer filenames (noun.animal,
     noun.body, noun.food, noun.time, verb.consumption, …) to category keys
     when hypernym traversal yields nothing.

This module is called FIRST by build_base.py — before Wiktionary structured
categories — because curated lists and hypernym rules are more reliable than
Wiktionary topic annotations, which are noisy and cause false positives.

Requires NLTK and the WordNet corpus:
    pip install nltk
    python -m nltk.downloader wordnet

Architecture position: imported by build_base.py.
"""

from __future__ import annotations

import functools

try:
    from nltk.corpus import wordnet as wn
    _WN_AVAILABLE = True
except ImportError:
    _WN_AVAILABLE = False

# ---------------------------------------------------------------------------
# Lexicographer filename → app category key.
# Only lexnames where the mapping is reliably precise are included.
# Intentionally omitted (too broad): noun.artifact, noun.person,
# noun.substance, noun.object, noun.state.
# ---------------------------------------------------------------------------

_LEXNAME_TO_CATEGORY: dict[str, str] = {
    "noun.animal":      "animals",
    "noun.body":        "body",
    "noun.food":        "food",
    "noun.plant":       "nature",
    "noun.time":        "time",
    "noun.quantity":    "numbers",
    "noun.feeling":     "emotions",
    # Natural physical objects (sun, moon, mountain, river, sea, rock, island).
    "noun.object":      "nature",
    # Atmospheric and natural events (rain, snow, wind, thunder, earthquake).
    "noun.phenomenon":  "nature",
    # Verbs of eating and drinking reliably indicate food/drink.
    "verb.consumption": "food",
}

# ---------------------------------------------------------------------------
# Specific anchor synsets for hypernym BFS.
# If any ancestor synset (full closure, not just first path) of a headword's
# most frequent synset matches a key here, the corresponding category is
# assigned.  These targets were chosen because they are precise enough that
# almost everything below them in WordNet belongs to the category.
# ---------------------------------------------------------------------------

_HYPERNYM_TO_CATEGORY: dict[str, str] = {
    "animal.n.01":           "animals",
    "body_part.n.01":        "body",
    "edible_fruit.n.01":     "fruits",
    "vegetable.n.01":        "vegetables",
    "clothing.n.01":         "clothing",
    "beverage.n.01":         "food",
    "food.n.01":             "food",
    "foodstuff.n.02":        "food",
    "relative.n.01":         "family",
    "time_period.n.01":      "time",
    "chromatic_color.n.01":  "colors",
    "achromatic_color.n.01": "colors",
    "natural_object.n.01":   "nature",
    "greeting.n.01":         "greetings",
}

# POS tag mapping: Wiktextract → NLTK WordNet constants.
_POS_MAP: dict[str, str] = {
    "noun": "n",
    "verb": "v",
    "adj":  "a",
    "adv":  "r",
    "name": "n",
}

# ---------------------------------------------------------------------------
# Curated word lists.  English-only: the concept-category link carries the
# category to all languages through the shared concept ID.
# ---------------------------------------------------------------------------

# Adjective and noun forms of basic color terms.
# noun.attribute is too broad; hypernym chromatic_color.n.01 covers adjectives
# only partially, so the curated list is the most reliable source.
_COLOR_WORDS: frozenset[str] = frozenset({
    "red", "blue", "green", "yellow", "orange", "purple", "violet", "pink",
    "black", "white", "grey", "gray", "brown", "beige", "cyan", "magenta",
    "turquoise", "navy", "maroon", "crimson", "scarlet", "indigo", "lavender",
    "ivory", "coral", "tan", "khaki", "silver", "golden",
    "colorful", "colourful",
})

# Core English family relationship terms.  noun.person is not mapped globally
# because it also covers professions, nationalities, etc.
_FAMILY_WORDS: frozenset[str] = frozenset({
    "mother", "father", "parent", "parents", "son", "daughter",
    "child", "children", "brother", "sister", "sibling", "siblings",
    "wife", "husband", "spouse", "grandmother", "grandfather",
    "grandparent", "grandparents", "grandchild", "grandchildren",
    "grandson", "granddaughter", "uncle", "aunt", "nephew", "niece",
    "cousin", "cousins", "baby", "infant", "toddler", "newborn",
    "stepmother", "stepfather", "stepson", "stepdaughter",
    "stepbrother", "stepsister", "stepchild", "stepparent",
    "mother-in-law", "father-in-law", "son-in-law", "daughter-in-law",
    "brother-in-law", "sister-in-law",
    "ancestor", "descendant", "offspring", "relative", "relatives",
    "kin", "kinsman", "kinswoman",
})

# Common English greetings, farewells, acknowledgements, and social phrases.
# Deliberately excludes function words (I, my, no) that also have interjection
# senses in Wiktionary — those should NOT get the greetings category.
_GREETING_WORDS: frozenset[str] = frozenset({
    "hello", "hi", "hey", "howdy", "greetings",
    "goodbye", "bye", "farewell", "ciao", "adieu", "adios",
    "please", "thanks", "thank", "sorry", "excuse", "pardon",
    "welcome", "cheers", "congratulations", "congratulation",
    "yeah", "yep", "nope", "okay", "ok",
    "indeed", "certainly", "absolutely",
})

# Common fruit names.  noun.food covers most fruits but not the subcategory.
_FRUIT_WORDS: frozenset[str] = frozenset({
    "apple", "orange", "banana", "grape", "strawberry", "lemon", "peach",
    "cherry", "mango", "pear", "plum", "apricot", "fig", "date",
    "pineapple", "watermelon", "melon", "kiwi", "papaya", "guava",
    "pomegranate", "coconut", "blueberry", "raspberry", "blackberry",
    "cranberry", "currant", "gooseberry", "tangerine", "mandarin",
    "clementine", "grapefruit", "lime", "nectarine",
})

# Common vegetable names.  noun.plant/noun.food covers them but not the subcategory.
_VEGETABLE_WORDS: frozenset[str] = frozenset({
    "carrot", "potato", "tomato", "onion", "garlic", "lettuce",
    "mushroom", "bean", "pea", "corn", "maize", "cucumber", "pepper",
    "spinach", "broccoli", "cabbage", "cauliflower", "celery",
    "asparagus", "artichoke", "eggplant", "aubergine", "zucchini",
    "courgette", "leek", "radish", "turnip", "beet", "beetroot",
    "parsley", "basil", "thyme", "rosemary", "sage", "mint",
    "chili", "chilli",
})

# Common clothing items.  noun.artifact is too broad to map globally.
_CLOTHING_WORDS: frozenset[str] = frozenset({
    "shirt", "dress", "trousers", "pants", "skirt", "jacket",
    "coat", "hat", "cap", "shoe", "shoes", "boot", "boots",
    "sock", "socks", "glove", "gloves", "scarf", "tie", "belt",
    "sweater", "jumper", "blouse", "jeans", "shorts", "underwear",
    "swimsuit", "uniform", "suit", "vest", "hoodie", "sweatshirt",
    "cardigan", "raincoat", "overcoat", "pyjamas", "pajamas",
    "sandal", "sandals", "sneaker", "sneakers", "heel", "heels",
    "mitten", "mittens", "beret", "bonnet", "helmet",
    "leggings", "tights", "stockings",
})

# Common home / furniture / dwelling terms.  noun.artifact is too broad.
_HOME_WORDS: frozenset[str] = frozenset({
    "house", "home", "room", "bed", "chair", "table", "desk", "sofa",
    "couch", "shelf", "wardrobe", "cupboard", "cabinet",
    "kitchen", "bathroom", "bedroom", "door", "window", "floor",
    "wall", "ceiling", "roof", "stairs", "garden", "yard", "garage",
    "basement", "attic", "apartment", "flat", "building", "hall",
    "curtain", "curtains", "carpet", "rug", "lamp",
    "pillow", "blanket", "sheet", "mattress",
    "bath", "bathtub", "shower", "sink", "toilet", "fridge",
    "refrigerator", "oven", "microwave", "dishwasher",
})

# Common health and medicine terms.  noun.person/noun.artifact are too broad.
_HEALTH_WORDS: frozenset[str] = frozenset({
    "doctor", "hospital", "nurse", "medicine", "drug", "pill",
    "tablet", "injection", "vaccine", "surgery", "operation",
    "disease", "illness", "sickness", "injury", "wound", "pain",
    "headache", "fever", "infection", "cancer", "diabetes",
    "allergy", "asthma", "fracture",
    "prescription", "pharmacy", "clinic", "emergency", "ambulance",
    "patient", "symptom", "diagnosis", "treatment", "therapy",
    "recovery", "bandage", "plaster",
    "sick", "ill",
})

# Food and drink words whose primary WordNet synset is noun.substance (water,
# salt) or noun.animal (fish), preventing reliable lexname or hypernym matching.
# These are universally recognized food/drink items and belong in the food category.
_FOOD_WORDS: frozenset[str] = frozenset({
    "water", "salt", "fish",
})

# Gloss keywords that identify noun.communication synsets as greetings.
# Used when the word itself is not in _GREETING_WORDS.
_GREETING_GLOSS_KEYWORDS: tuple[str, ...] = (
    "greeting", "farewell", "affirmative", "negative",
    "exclamation", "interjection",
)


@functools.lru_cache(maxsize=4096)
def _hypernym_category(synset_name: str) -> str | None:
    """BFS over the full hypernym closure of a synset; return first matching category.

    Checks every ancestor synset (not just the first hypernym path) against
    _HYPERNYM_TO_CATEGORY.  Returns the category of the shallowest matching
    ancestor, or None if no ancestor is in the table.

    Args:
        synset_name: WordNet synset name string, e.g. 'horse.n.01'.

    Returns:
        A category key string or None.
    """
    try:
        ss = wn.synset(synset_name)
    except Exception:
        return None

    visited: set[str] = set()
    # BFS queue holds synset name strings to avoid holding synset objects.
    queue: list[str] = [h.name() for h in ss.hypernyms()]
    while queue:
        name = queue.pop(0)
        if name in visited:
            continue
        visited.add(name)
        cat = _HYPERNYM_TO_CATEGORY.get(name)
        if cat:
            return cat
        try:
            parent = wn.synset(name)
            queue.extend(h.name() for h in parent.hypernyms())
        except Exception:
            continue
    return None


@functools.lru_cache(maxsize=8192)
def get_wordnet_category(word: str, pos: str) -> str | None:
    """Return an app category key for an English word+POS.

    Resolution order (first match wins):
    1. Curated subcategory lists: fruits, vegetables, clothing, home, health.
    2. Curated color words (adj/noun).
    3. Curated family words (noun).
    4. Curated greeting words (explicit list only — NOT blanket interjection POS,
       which would catch 'I', 'my', 'he', etc.).
    5. Curated food words (water, salt, fish — noun.substance/noun.animal cases).
    6. WordNet hypernym BFS on the most frequent synset → _HYPERNYM_TO_CATEGORY.
    7. WordNet lexname of the most frequent synset → _LEXNAME_TO_CATEGORY.
    8. noun.communication synset with a greeting/farewell gloss.

    Args:
        word: The English headword (lowercase dictionary form).
        pos:  Wiktextract POS string: "noun", "verb", "adj", "adv", "intj", etc.

    Returns:
        A category key string (e.g. "food", "animals") or None.
    """
    if not _WN_AVAILABLE:
        return None

    word_lower = word.lower()

    # 1. Curated subcategory lists — checked first because they are more
    #    specific than lexname or hypernym (e.g. apple → fruits, not food).
    if word_lower in _FRUIT_WORDS and pos == "noun":
        return "fruits"
    if word_lower in _VEGETABLE_WORDS and pos == "noun":
        return "vegetables"
    if word_lower in _CLOTHING_WORDS and pos in ("noun", "adj"):
        return "clothing"
    if word_lower in _HOME_WORDS and pos == "noun":
        return "home"
    if word_lower in _HEALTH_WORDS and pos in ("noun", "adj"):
        return "health"

    # 2. Color words: adj/noun forms — noun.attribute is too broad to map globally.
    if word_lower in _COLOR_WORDS and pos in ("adj", "noun"):
        return "colors"

    # 3. Family words: more precise than noun.person.
    if word_lower in _FAMILY_WORDS and pos == "noun":
        return "family"

    # 4. Greetings: curated words only.  The interjection POS blanket is
    #    intentionally absent — it also fires on "I", "my", "he", etc.
    if word_lower in _GREETING_WORDS:
        return "greetings"

    # 5. Food words whose WordNet classification would miss them.
    if word_lower in _FOOD_WORDS and pos == "noun":
        return "food"

    # 6 & 7: WordNet synset lookup.
    wn_pos = _POS_MAP.get(pos)
    if wn_pos is None:
        return None

    synsets = wn.synsets(word_lower, pos=wn_pos)
    if not synsets:
        return None

    top_synset = synsets[0]

    # 6. Hypernym BFS: check whether any ancestor synset is an anchor category.
    #    This catches words like horse→animal.n.01, tooth→body_part.n.01,
    #    hat→clothing.n.01, edible_fruit.n.01, relative.n.01, time_period.n.01.
    hyp_cat = _hypernym_category(top_synset.name())
    if hyp_cat:
        return hyp_cat

    # 7. Lexname fallback: covers noun.animal, noun.body, noun.food, noun.time,
    #    noun.quantity, noun.feeling, noun.object, noun.phenomenon, verb.consumption.
    lexname = top_synset.lexname()
    cat = _LEXNAME_TO_CATEGORY.get(lexname)
    if cat:
        return cat

    # 8. noun.communication synset with a greeting/farewell gloss.
    if lexname == "noun.communication":
        gloss = top_synset.definition().lower()
        if any(kw in gloss for kw in _GREETING_GLOSS_KEYWORDS):
            return "greetings"

    return None


def is_available() -> bool:
    """Return True if NLTK WordNet corpus is importable and usable.

    Used by build_base.py to log a warning when WordNet is unavailable
    rather than failing silently.

    Returns:
        True if NLTK and WordNet are installed and working.
    """
    return _WN_AVAILABLE
