# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Land cards in your graveyard have dredge 2.\"" do
  include_context "two player game"

  let(:text) { "Parsed Dredger {2}{G}\nEnchantment\nLand cards in your graveyard have dredge 2.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedDredger)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Dredger", owner: p1)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets a land in your graveyard dredge 2" do
    forest = Card("Forest", owner: p1)
    p1.graveyard.add(forest)
    library_size = p1.library.count

    p1.dredge!(forest)

    expect(p1.hand.cards).to include(forest)
    expect(p1.library.count).to eq(library_size - 2)
  end

  it "does not give dredge to a nonland card" do
    bears = Card("Grizzly Bears", owner: p1)
    p1.graveyard.add(bears)

    expect { p1.dredge!(bears) }.to raise_error(Magic::Error)
  end
end
