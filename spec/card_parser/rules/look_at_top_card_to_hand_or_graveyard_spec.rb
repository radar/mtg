# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Look at the top card of your library. If it's a creature card, you may reveal it and put it into your hand. If you don't put the card into your hand, you may put it into your graveyard." do
  include_context "two player game"

  let(:text) do
    "Parsed Land Scout {1}{G}\nCreature — Elf Scout\nWhenever a land you control enters, look at the top card of your library. If it's a creature card, you may reveal it and put it into your hand. If you don't put the card into your hand, you may put it into your graveyard.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLandScout)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Land Scout", owner: p1)
  end

  def play_forest_over(top)
    p1.library.add(top)
    ResolvePermanent("Forest", owner: p1)
    game.settle!
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a creature card into hand" do
    bears = Card("Grizzly Bears", owner: p1)
    play_forest_over(bears)
    game.resolve_choice!(target: bears)
    expect(p1.hand.cards).to include(bears)
  end

  it "puts the top card into the graveyard when not taken" do
    bears = Card("Grizzly Bears", owner: p1)
    play_forest_over(bears)
    game.resolve_choice!(to_graveyard: true)
    expect(p1.graveyard.cards).to include(bears)
    expect(p1.hand.cards).not_to include(bears)
  end

  it "leaves the card on top when skipped" do
    bears = Card("Grizzly Bears", owner: p1)
    play_forest_over(bears)
    game.skip_choice!
    expect(p1.library.first).to eq(bears)
  end

  it "offers no hand pick for a noncreature card" do
    forest = Card("Forest", owner: p1)
    play_forest_over(forest)
    game.resolve_choice!(to_graveyard: true)
    expect(p1.graveyard.cards).to include(forest)
  end
end
