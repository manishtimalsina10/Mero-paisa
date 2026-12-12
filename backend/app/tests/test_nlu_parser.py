from decimal import Decimal

from app.modules.voice.nlu_parser import parse_transcript


def test_romanized_nepali_implicit_expense_from_category_alone():
    # No explicit verb ("spent"/"kharcha") -- just names what was bought.
    result = parse_transcript("50 rupaya ko chiya khaja")
    assert result.type == "expense"
    assert result.amount == Decimal("50")
    assert result.category_suggestion == "Food"


def test_romanized_nepali_explicit_expense_verb():
    result = parse_transcript("aaja maile 500 kharcha garey khana ma")
    assert result.type == "expense"
    assert result.amount == Decimal("500")
    assert result.category_suggestion == "Food"


def test_romanized_nepali_income():
    result = parse_transcript("salary 35000 paye")
    assert result.type == "income"
    assert result.amount == Decimal("35000")
    assert result.category_suggestion == "Salary"


def test_devanagari_expense_unchanged():
    result = parse_transcript("आज मैले खानामा ५०० रुपैयाँ खर्च गरेँ।")
    assert result.type == "expense"
    assert result.amount == Decimal("500")
    assert result.category_suggestion == "Food"


def test_no_category_and_no_verb_leaves_type_undetermined():
    result = parse_transcript("hello there")
    assert result.type is None
    assert result.category_suggestion is None


def test_romanized_nepali_bhat_is_food_expense():
    result = parse_transcript("50 ko bhat")
    assert result.type == "expense"
    assert result.amount == Decimal("50")
    assert result.category_suggestion == "Food"


def test_romanized_nepali_money_received_from_person_is_income():
    result = parse_transcript("100 rabin bata aayo")
    assert result.type == "income"
    assert result.amount == Decimal("100")


def test_romanized_nepali_money_given_to_person_is_expense():
    result = parse_transcript("200 abhishek lai diye")
    assert result.type == "expense"
    assert result.amount == Decimal("200")


def test_default_expense_type_does_not_inflate_confidence_like_explicit_verb():
    implicit = parse_transcript("50 rupaya ko chiya khaja")
    explicit = parse_transcript("50 kharcha chiya khaja")
    assert implicit.confidence < explicit.confidence
