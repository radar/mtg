# frozen_string_literal: true

require "spec_helper"

RSpec.describe "During your turn, nonland permanent cards in your graveyard have retrace." do
  include_context "two player game"

  let(:text) do
    "Parsed Retracer {1}{G}\nCreature — Bear\nDuring your turn, nonland permanent cards in your graveyard have retrace.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRetracer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:retracer) { ResolvePermanent("Parsed Retracer", owner: p1) }
  let!(:bears) { Card("Grizzly Bears", owner: p1) }
  let!(:forest) { Card("Forest", owner: p1) }

  before do
    game.tick!
    p1.graveyard.add(bears)
    p1.hand.add(forest)
    p1.add_mana(green: 2)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "casts a nonland permanent card from the graveyard by discarding a land" do
    p1.cast(card: bears) { |a| a.pay_mana(generic: { green: 1 }, green: 1).pay_discard(forest) }
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
    expect(p1.graveyard.cards).to include(forest)
  end

  it "does not work on the opponent's turn" do
    game.next_turn
    go_to_main_phase_for!(p2)
    p1.add_mana(green: 2)

    expect do
      p1.cast(card: bears) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }
    end.to raise_error(Magic::IllegalAction)
  end
end
