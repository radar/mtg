# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, if you attacked this turn, exile the top two cards of your library. Choose one of them. Until the end of your next turn, you may play that card." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Strongbox Raider {2}{R}{R}\nCreature — Orc Pirate\n" \
      "Raid — When this creature enters, if you attacked this turn, exile the top two cards of your library. " \
      "Choose one of them. Until the end of your next turn, you may play that card.\n5/2\n"
  end

  before { load_card(text) }

  let(:cards) { 2.times.map { Card("Grizzly Bears", owner: p1) } }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the top two and lets you play the chosen one until the end of your next turn" do
    attacker = ResolvePermanent("Savannah Lions", owner: p1)
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker:, target: p2)
    current_turn.attackers_declared!
    game.settle!
    cards.reverse_each { p1.library.add(_1) }

    ResolvePermanent("Parsed Strongbox Raider", owner: p1)
    expect(cards.map(&:zone)).to all(be_exile)
    game.resolve_choice!(target: cards.first)

    expect(game.play_permissions.permits?(cards.first, p1)).to be(true)
    expect(game.play_permissions.permits?(cards.last, p1)).to be(false)
    game.next_turn
    expect(game.play_permissions.permits?(cards.first, p1)).to be(true)
    game.next_turn
    game.next_turn
    expect(game.play_permissions.permits?(cards.first, p1)).to be(false)
  end

  it "does nothing without an attack this turn" do
    go_to_main_phase!
    ResolvePermanent("Parsed Strongbox Raider", owner: p1)
    expect(game.choices).to be_empty
  end
end
