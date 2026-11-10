# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Escape—{cost}, Exile N other cards from your graveyard" do
  include_context "two player game"

  let(:text) do
    "Parsed Escapee {R}{R}\nCreature — Elemental\nWhen ~ enters, sacrifice it unless it escaped.\n" \
      "Escape—{R}{R}{W}{W}, Exile two other cards from your graveyard.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEscapee)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "defines the escape cost and the exile requirement" do
    card = Card("Parsed Escapee", owner: p1)
    expect(card.escape_cost).to eq(Magic::Costs::Mana.new(red: 2, white: 2))
    expect(card.escape_exile_valid?([1, 2])).to be(true)
    expect(card.escape_exile_valid?([1])).to be(false)
  end
end
