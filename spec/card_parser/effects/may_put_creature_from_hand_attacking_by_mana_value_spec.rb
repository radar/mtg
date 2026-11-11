# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever ~ attacks, you may put a creature card with mana value X or less from your hand onto the battlefield tapped and attacking, where X is the number of attacking creatures you control." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Kinscaer {2}{W}
      Creature — Kithkin Soldier
      Whenever ~ attacks, you may put a creature card with mana value X or less from your hand onto the battlefield tapped and attacking, where X is the number of attacking creatures you control.
      2/2
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:sentry) { ResolvePermanent("Parsed Kinscaer", owner: p1) }

  def attack!(*attackers)
    skip_to_combat!
    current_turn.declare_attackers!
    attackers.each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.settle!
    game.stack.resolve!
  end

  it "offers only creatures with mana value at most the number of attackers" do
    one_drop = Card("Savannah Lions", owner: p1)
    two_drop = Card("Grizzly Bears", owner: p1)
    p1.hand.add(one_drop)
    p1.hand.add(two_drop)
    attack!(sentry)

    expect(game.choices.first.choices).to eq([one_drop])
  end

  it "counts every attacking creature you control" do
    other = ResolvePermanent("Courser Of Kruphix", owner: p1)
    two_drop = Card("Grizzly Bears", owner: p1)
    p1.hand.add(two_drop)
    attack!(sentry, other)
    game.resolve_choice!(targets: [two_drop])

    permanent = p1.creatures.find { _1.name == "Grizzly Bears" }
    expect(permanent).to be_tapped
    expect(current_turn.combat.attacking?(permanent)).to be(true)
  end
end
