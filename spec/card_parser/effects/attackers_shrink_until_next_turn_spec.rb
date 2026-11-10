# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Until your next turn, whenever a creature attacks you or a planeswalker you control, it gets -2/-0 until end of turn." do
  include_context "two player game"

  let(:text) do
    "Parsed Shrink Saga {1}{U}\nEnchantment — Saga\n" \
      "I — Until your next turn, whenever a creature attacks you or a planeswalker you control, it gets -2/-0 until end of turn.\n" \
      "II — Draw a card.\nIII — Draw a card.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedShrinkSaga)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    ResolvePermanent("Parsed Shrink Saga", owner: p1, summoning_sick: true)
    game.settle!
  end

  let!(:attacker) { ResolvePermanent("Colossal Dreadmaw", owner: p2) }

  def attack(target)
    game.next_turn
    go_to_main_phase!
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(attacker, target:)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives -2/-0 to a creature attacking you" do
    attack(p1)

    expect(attacker.power).to eq(4)
  end

  it "does nothing to a creature attacking someone else" do
    mine = ResolvePermanent("Colossal Dreadmaw", owner: p1)
    game.next_turn
    go_to_main_phase!
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(mine, target: p2)
    current_turn.attackers_declared!
    game.settle!

    expect(mine.power).to eq(6)
  end
end
