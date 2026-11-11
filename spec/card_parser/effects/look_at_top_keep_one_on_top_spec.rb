# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, if you attacked this turn, look at the top three cards of your library. You may put one of those cards back on top of your library. Put the rest into your graveyard." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Gutless Plunderer {2}{B}\nCreature — Skeleton Pirate\nDeathtouch\n" \
      "Raid — When this creature enters, if you attacked this turn, look at the top three cards of your library. " \
      "You may put one of those cards back on top of your library. Put the rest into your graveyard.\n2/2\n"
  end

  before { load_card(text) }

  let(:cards) { 3.times.map { Card("Grizzly Bears", owner: p1) } }

  def attack!
    attacker = ResolvePermanent("Savannah Lions", owner: p1)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker:, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "after attacking" do
    before do
      attack!
      cards.reverse_each { p1.library.add(_1) }
      ResolvePermanent("Parsed Gutless Plunderer", owner: p1)
    end

    it "keeps the chosen card on top and puts the rest into the graveyard" do
      game.resolve_choice!(target: cards[1])
      expect(p1.library.cards.first).to eq(cards[1])
      expect(cards[0].zone).to be_graveyard
      expect(cards[2].zone).to be_graveyard
    end

    it "puts all three into the graveyard when declined" do
      game.skip_choice!
      expect(cards.map(&:zone)).to all(be_graveyard)
    end
  end

  it "does nothing without an attack this turn" do
    go_to_main_phase!
    ResolvePermanent("Parsed Gutless Plunderer", owner: p1)
    expect(game.choices).to be_empty
  end
end
