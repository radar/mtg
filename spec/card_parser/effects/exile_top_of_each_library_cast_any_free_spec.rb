# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever ~ attacks, exile the top card of each player's library, then you may cast any number of spells from among those cards without paying their mana costs." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Etali {4}{R}{R}\nLegendary Creature — Elder Dinosaur\n" \
      "Whenever Parsed Etali attacks, exile the top card of each player's library, then you may cast any number of spells " \
      "from among those cards without paying their mana costs.\n6/6\n"
  end

  before { load_card(text) }

  let!(:etali) { ResolvePermanent("Parsed Etali", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }
  let(:goblin) { Card("Raging Goblin", owner: p2) }

  def attack
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: etali, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "with creatures on top of both libraries" do
    before do
      skip_to_combat!
      p1.library.add(bears)
      p2.library.add(goblin)
      attack
    end

    it "exiles both and casts each for free" do
      expect(bears.zone).to be_exile
      expect(goblin.zone).to be_exile

      game.resolve_choice!(target: bears)
      game.resolve_choice!(target: goblin)
      game.stack.resolve!

      expect(p1.creatures.map(&:name)).to include("Grizzly Bears", "Raging Goblin")
      expect(p1.mana_pool.values.sum).to eq(0)
    end

    it "leaves the cards in exile when declined" do
      game.skip_choice!
      expect(game.choices).to be_empty
      expect(bears.zone).to be_exile
      expect(goblin.zone).to be_exile
    end
  end

  it "doesn't offer lands" do
    skip_to_combat!
    p1.library.add(Card("Forest", owner: p1))
    p2.library.add(Card("Forest", owner: p2))
    attack
    expect(game.choices).to be_empty
  end
end
