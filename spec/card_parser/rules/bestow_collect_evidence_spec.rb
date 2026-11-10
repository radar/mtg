# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Bestow—{R}, Collect evidence 6." do
  include_context "two player game"

  let(:text) do
    "Parsed Evidence Phoenix {2}{R}\nEnchantment Creature — Phoenix\n" \
      "Flying, haste\nBestow—{R}, Collect evidence 6.\n" \
      "Enchanted creature gets +2/+2 and has flying and haste.\n" \
      "You may cast ~ from your graveyard using its bestow ability.\n" \
      "2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEvidencePhoenix)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:card) { Magic::Cards::ParsedEvidencePhoenix.new(game: game, owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "has a bestow cost of {R}" do
    expect(card.bestow_cost.red).to eq(1)
  end

  it "needs six mana value of evidence" do
    expect(card.bestow_collect_evidence).to eq(6)
  end

  it "can be cast from the graveyard using bestow" do
    expect(card.bestow_from_graveyard?).to be(true)
  end
end
