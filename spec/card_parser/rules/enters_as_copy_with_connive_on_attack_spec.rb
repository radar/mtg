# frozen_string_literal: true

require "spec_helper"

RSpec.describe %(You may have ~ enter as a copy of any creature on the battlefield, except it has "Whenever ~ attacks, it connives.") do
  include_context "two player game"

  let(:text) do
    "Parsed Doppel Rogue {2}{U}{U}\nCreature — Shapeshifter Rogue\n" \
      "You may have ~ enter as a copy of any creature on the battlefield, except it has \"Whenever ~ attacks, it connives.\"\n" \
      "0/0\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDoppelRogue)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast_rogue
    p1.add_mana(blue: 4)
    p1.cast(card: Card("Parsed Doppel Rogue", owner: p1)) { _1.pay_mana(generic: { blue: 2 }, blue: 2) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "can enter as a copy of a creature" do
    cast_rogue
    game.resolve_choice!
    game.resolve_choice!(target: bears)
    game.settle!

    rogue = p1.creatures.first
    expect(rogue.name).to eq("Grizzly Bears")
    expect([rogue.power, rogue.toughness]).to eq([2, 2])
  end

  it "dies as a 0/0 if the copy is declined" do
    cast_rogue
    game.skip_choice!
    game.settle!

    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Doppel Rogue")
  end

  it "connives when the copy attacks" do
    cast_rogue
    game.resolve_choice!
    game.resolve_choice!(target: bears)
    game.settle!
    rogue = p1.creatures.first
    rogue.grant_haste!
    game.tick!

    hand_size = p1.hand.cards.count
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: rogue, target: p2)
    current_turn.attackers_declared!
    game.settle!

    expect(p1.hand.cards.count).to eq(hand_size + 1)
  end
end
