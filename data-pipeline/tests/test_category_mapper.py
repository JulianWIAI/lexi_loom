"""Tests for pipeline/category_mapper.py.

Verifies that known Wiktextract topic strings map to the expected category
keys, that map_wikt_categories handles structured name strings correctly,
and that unknown inputs return an empty list.
"""

import pytest
from pipeline.category_mapper import get_all_categories, map_topics, map_wikt_categories


# ---------------------------------------------------------------------------
# map_topics (plain string topics)
# ---------------------------------------------------------------------------

def test_food_topic() -> None:
    """'food' topic maps to the 'food' category."""
    assert 'food' in map_topics(['food'])


def test_fruit_to_fruits() -> None:
    """'fruit' topic maps to the 'fruits' category (separate from food)."""
    assert 'fruits' in map_topics(['fruit'])
    assert 'food' not in map_topics(['fruit'])


def test_vegetable_to_vegetables() -> None:
    """'vegetable' topic maps to the 'vegetables' category."""
    assert 'vegetables' in map_topics(['vegetable'])


def test_finance_to_work() -> None:
    """'finance' topic maps to the 'work' category."""
    assert 'work' in map_topics(['finance'])


def test_anatomy_to_body() -> None:
    """'anatomy' topic maps to the 'body' category."""
    assert 'body' in map_topics(['anatomy'])


def test_multiple_topics() -> None:
    """Multiple matching topics return multiple categories."""
    result = map_topics(['medicine', 'anatomy'])
    assert 'health' in result
    assert 'body' in result


def test_unknown_topic_empty() -> None:
    """An unrecognised topic returns an empty list."""
    assert map_topics(['gibberish_xyz']) == []


def test_empty_topics_empty() -> None:
    """Empty topic list returns empty list."""
    assert map_topics([]) == []


def test_result_is_sorted_by_sort_order() -> None:
    """Results are returned in sort_order order, not insertion order."""
    result = map_topics(['zoology', 'food'])
    # 'food' (sort_order 1) must come before 'animals' (sort_order 10).
    assert result.index('food') < result.index('animals')


# ---------------------------------------------------------------------------
# map_wikt_categories (senses[].categories[].name values)
# ---------------------------------------------------------------------------

def test_wikt_food_and_drink() -> None:
    """'en:Food and drink' maps to 'food'."""
    assert map_wikt_categories(['en:Food and drink']) == ['food']


def test_wikt_family() -> None:
    """'en:Family' maps to 'family'."""
    assert map_wikt_categories(['en:Family']) == ['family']


def test_wikt_colors() -> None:
    """'en:Colors' maps to 'colors'."""
    assert map_wikt_categories(['en:Colors']) == ['colors']


def test_wikt_colours_variant() -> None:
    """'en:Colours' (British spelling) maps to 'colors'."""
    assert map_wikt_categories(['en:Colours']) == ['colors']


def test_wikt_body_parts() -> None:
    """'en:Body parts' maps to 'body'."""
    assert map_wikt_categories(['en:Body parts']) == ['body']


def test_wikt_fruits_separate_category() -> None:
    """'en:Fruits' maps to 'fruits', not 'food'."""
    result = map_wikt_categories(['en:Fruits'])
    assert 'fruits' in result
    assert 'food' not in result


def test_wikt_vegetables_separate_category() -> None:
    """'en:Vegetables' maps to 'vegetables', not 'food'."""
    result = map_wikt_categories(['en:Vegetables'])
    assert 'vegetables' in result
    assert 'food' not in result


def test_wikt_greetings() -> None:
    """'en:Greetings' maps to 'greetings'."""
    assert map_wikt_categories(['en:Greetings']) == ['greetings']


def test_wikt_multiple_names() -> None:
    """Multiple names produce multiple categories."""
    result = map_wikt_categories(['en:Family', 'en:Body parts'])
    assert 'family' in result
    assert 'body' in result


def test_wikt_prefix_stripped() -> None:
    """Language prefix before ':' is stripped before lookup."""
    # 'fr:Famille' should work the same as 'en:Family' after prefix strip.
    # 'famille' is not in the map, but 'family' is — this tests the strip logic.
    # Using 'en:Animals' (definitely in the map) to confirm prefix stripping.
    assert map_wikt_categories(['en:Animals']) == ['animals']


def test_wikt_case_insensitive() -> None:
    """Name lookup is case-insensitive (normalized to lowercase)."""
    assert map_wikt_categories(['en:FOOD AND DRINK']) == ['food']


def test_wikt_unknown_name_empty() -> None:
    """An unrecognised category name returns an empty list."""
    assert map_wikt_categories(['en:Completely Unknown Category XYZ']) == []


def test_wikt_empty_list_empty() -> None:
    """Empty name list returns empty list."""
    assert map_wikt_categories([]) == []


def test_wikt_no_exact_substring_match() -> None:
    """'en:Teamwork' must NOT map to 'work' — exact post-prefix match only."""
    # Topics could have 'work' as a substring; the wikt map must NOT do that.
    assert map_wikt_categories(['en:Teamwork']) == []


def test_wikt_sorted_by_sort_order() -> None:
    """Results are sorted by sort_order."""
    result = map_wikt_categories(['en:Animals', 'en:Fruits'])
    # 'fruits' (sort_order 2) must come before 'animals' (sort_order 10).
    assert result.index('fruits') < result.index('animals')


# ---------------------------------------------------------------------------
# get_all_categories
# ---------------------------------------------------------------------------

def test_get_all_categories_has_18() -> None:
    """Updated category list has exactly 18 categories."""
    cats = get_all_categories()
    assert len(cats) == 18


def test_new_categories_present() -> None:
    """fruits, vegetables, and greetings categories are present."""
    keys = {cat['key'] for cat in get_all_categories()}
    assert 'fruits' in keys
    assert 'vegetables' in keys
    assert 'greetings' in keys


def test_all_categories_have_required_keys() -> None:
    """Every category dict has key, sort_order, icon, and name_en."""
    for cat in get_all_categories():
        assert 'key' in cat
        assert 'sort_order' in cat
        assert 'icon' in cat
        assert 'name_en' in cat


def test_category_keys_unique() -> None:
    """No two categories share the same key."""
    keys = [cat['key'] for cat in get_all_categories()]
    assert len(keys) == len(set(keys))
