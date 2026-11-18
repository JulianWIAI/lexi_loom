"""Tests for pipeline/category_mapper.py.

Verifies that known Wiktextract topic strings map to the expected category
keys and that unknown topics return an empty list.
"""

import pytest
from pipeline.category_mapper import get_all_categories, map_topics


def test_food_topic() -> None:
    """'food' topic maps to the 'food' category."""
    assert 'food' in map_topics(['food'])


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
    # 'food' has sort_order 1, 'animals' has sort_order 8.
    assert result.index('food') < result.index('animals')


def test_get_all_categories_has_15() -> None:
    """Phase 0 defines exactly 15 categories."""
    cats = get_all_categories()
    assert len(cats) == 15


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
