# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Reveal the top four cards of your library. You may put a permanent card from among them into your hand. Put the rest into your graveyard." do
  include_context "two player game"

  let(:text) do
    "Parsed Rumble Maker {2}{B}\nSorcery\nReveal the top four cards of your library. You may put a permanent card from among them into your hand. Put the rest into your graveyard. Create a 0/1 colorless Eldrazi Spawn creature token with \"Sacrifice this token: Add {C}.\"\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRumbleMaker)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    4.times { p1.library.add(Card("Grizzly Bears", owner: p1)) }
    p1.library.add(Card("Meltdown", owner: p1))
    card = Card("Parsed Rumble Maker", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 3)
    p1.cast(card: card) { |a| a.pay_mana(generic: { black: 2 }, black: 1) }
    game.stack.resolve!
    game.settle!
  end

  def spawn = p1.creatures.select { _1.name == "Eldrazi Spawn" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "offers only permanent cards among the revealed four" do
    expect(game.choices.first.choices.map(&:name)).to eq(["Grizzly Bears"] * 3)
  end

  it "puts the chosen card in hand, the rest in the graveyard, and makes a Spawn" do
    bears = game.choices.first.choices.first
    game.resolve_choice!(target: bears)
    game.settle!

    expect(p1.hand.cards).to include(bears)
    expect(p1.graveyard.cards.map(&:name)).to include("Meltdown")
    expect(p1.graveyard.cards.count { _1.name == "Grizzly Bears" }).to eq(2)
    expect(spawn.size).to eq(1)
  end

  it "still puts the cards in the graveyard and makes a Spawn when none is taken" do
    game.skip_choice!
    game.settle!

    expect(p1.graveyard.cards.count { _1.name == "Grizzly Bears" }).to eq(3)
    expect(spawn.size).to eq(1)
  end
end
