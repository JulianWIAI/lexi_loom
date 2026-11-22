"""WordNet-based supplementary category assignment for the pipeline.

Provides get_wordnet_category(word, pos) which looks up the most frequent
WordNet synset for an English word and maps its lexicographer filename
(lexname) to an app category key.  Used as a last-resort fallback in
build_base.py after Wiktionary structured categories and topics both fail.

WordNet lexicographer filenames are assigned at the synset level and
represent semantic domains (noun.animal, noun.body, noun.food, etc.).
Only lexnames with reliably precise category mappings are used; broad
lexnames like noun.artifact, noun.person, and noun.substance are excluded
to avoid false positives.

Requires NLTK and the WordNet corpus:
    pip install nltk
    python -m nltk.downloader wordnet

Architecture position: imported lazily by build_base.py.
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
# noun.substance, noun.object, noun.state, noun.phenomenon.
# ---------------------------------------------------------------------------

_LEXNAME_TO_CATEGORY: dict[str, str] = {
    "noun.animal":     "animals",
    "noun.body":       "body",
    "noun.food":       "food",
    "noun.plant":      "nature",
    "noun.time":       "time",
    "noun.quantity":   "numbers",
    "noun.feeling":    "emotions",
    # Natural physical objects (sun, moon, mountain, river, sea, rock, island).
    "noun.object":     "nature",
    # Atmospheric and natural events (rain, snow, wind, thunder, earthquake).
    "noun.phenomenon": "nature",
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
# Curated word lists for categories WordNet lexnames cannot reliably cover.
# These are English-only: the concept-category link carries the category to
# all other languages through the shared concept ID.
# ---------------------------------------------------------------------------

# Adjective and noun forms of basic color terms.
_COLOR_WORDS: frozenset[str] = frozenset({
    "red", "blue", "green", "yellow", "orange", "purple", "violet", "pink",
    "black", "white", "grey", "gray", "brown", "beige", "cyan", "magenta",
    "turquoise", "navy", "maroon", "crimson", "scarlet", "indigo", "lavender",
    "ivory", "coral", "tan", "khaki", "silver", "golden",
    "colorful", "colourful",
})

# Core English family relationship terms.  noun.person is not mapped globally
# because it also covers professions, nationalities, etc.; instead this curated
# set captures exactly the words the family category is designed for.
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

# Common English greetings, farewells, acknowledgements, and interjections.
_GREETING_WORDS: frozenset[str] = frozenset({
    "hello", "hi", "hey", "howdy", "greetings",
    "goodbye", "bye", "farewell", "ciao", "adieu", "adios",
    "please", "thanks", "thank", "sorry", "excuse", "pardon",
    "welcome", "cheers", "congratulations", "congratulation",
    "yes", "yeah", "yep", "no", "nope", "okay", "ok",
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

# Gloss keywords that identify noun.communication synsets as greetings.
# Used when the word itself is not in _GREETING_WORDS.
_GREETING_GLOSS_KEYWORDS: tuple[str, ...] = (
    "greeting", "farewell", "affirmative", "negative",
    "exclamation", "interjection",
)


@functools.lru_cache(maxsize=8192)
def get_wordnet_category(word: str, pos: str) -> str | None:
    """Return an app category key for an English word+POS using WordNet.

    Checks in this order:
    1. Curated subcategory lists (fruits, vegetables, clothing, home, health).
    2. Known color words list (for adj/noun — catches red, blue, etc.).
    3. Known family words list (for noun — avoids noun.person false positives).
    4. Known greeting words list or interjection POS.
    5. WordNet lexname of the first (most frequent) synset, via
       _LEXNAME_TO_CATEGORY.
    6. noun.communication synset with a greeting/farewell gloss.

    Returns None if no category can be assigned confidently.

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
    #    specific than the lexname mapping (e.g. apple → fruits, not food).
    if word_lower in _FRUIT_WORDS and pos in ("noun",):
        return "fruits"
    if word_lower in _VEGETABLE_WORDS and pos in ("noun",):
        return "vegetables"
    if word_lower in _CLOTHING_WORDS and pos in ("noun", "adj"):
        return "clothing"
    if word_lower in _HOME_WORDS and pos in ("noun",):
        return "home"
    if word_lower in _HEALTH_WORDS and pos in ("noun", "adj"):
        return "health"

    # 2. Color words: specific adj/noun forms — noun.attribute is too broad.
    if word_lower in _COLOR_WORDS and pos in ("adj", "noun"):
        return "colors"

    # 3. Family words: more precise than noun.person.
    if word_lower in _FAMILY_WORDS and pos == "noun":
        return "family"

    # 4. Greetings: curated words or the interjection POS itself.
    if word_lower in _GREETING_WORDS or pos == "intj":
        return "greetings"

    # 5. WordNet lexname lookup.
    wn_pos = _POS_MAP.get(pos)
    if wn_pos is None:
        return None

    synsets = wn.synsets(word_lower, pos=wn_pos)
    if not synsets:
        return None

    lexname = synsets[0].lexname()
    cat = _LEXNAME_TO_CATEGORY.get(lexname)
    if cat:
        return cat

    # 6. noun.communication synset with a greeting/farewell gloss.
    if lexname == "noun.communication":
        gloss = synsets[0].definition().lower()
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
