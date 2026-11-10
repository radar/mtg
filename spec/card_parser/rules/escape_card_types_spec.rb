# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Escape—{2}{B}, Exile any number of other cards from your graveyard with four or more card types among them." do
  include_context "two player game"

  let(:text) do
    "Parsed Escapegoyf {B}\nCreature — Lhurgoyf\n" \
      "Escape—{2}{B}, Exile any number of other cards from your graveyard with four or more card types among them.\n0/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEscapegoyf)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:card) { Card("Parsed Escapegoyf", owner: p1) }

  def graveyard_cards(*names) = names.map { Card(_1, owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "has the escape cost" do
    expect(card.escape_cost).to eq(Magic::Costs::Mana.new(generic: 2, black: 1))
  end

  it "rejects exiled cards with only three card types among them" do
    cards = graveyard_cards("Lightning Bolt", "Island", "Grizzly Bears", "Titanic Growth")

    expect(card.escape_exile_valid?(cards)).to be(false)
  end

  it "accepts exiled cards with four card types among them" do
    cards = graveyard_cards("Lightning Bolt", "Island", "Grizzly Bears", "Sol Ring")

    expect(card.escape_exile_valid?(cards)).to be(true)
  end
end
