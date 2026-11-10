# frozen_string_literal: true

require "spec_helper"

RSpec.describe "deals damage equal to the sacrificed artifact's mana value" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedSacCannon)
      source = Magic::CardGenerator.generate(
        Magic::CardParser.parse("Parsed Sac Cannon {2}{R}\nCreature — Giant\n{3}{R}, Sacrifice an artifact: ~ deals damage equal to the sacrificed artifact's mana value to any target.\n3/3\n")
      )
      TOPLEVEL_BINDING.eval(source)
    end
    go_to_main_phase!
  end

  let!(:cannon) { ResolvePermanent("Parsed Sac Cannon", owner: p1) }
  let!(:sol_ring) { ResolvePermanent("Sol Ring", owner: p1) }

  it "sacrifices the artifact and deals its mana value to the target" do
    p1.add_mana(red: 4)
    p1.activate_ability(ability: cannon.activated_abilities.first) do
      _1.targeting(p2)
      _1.pay_mana(generic: { red: 3 }, red: 1)
      _1.pay_sacrifice(sol_ring)
    end
    game.stack.resolve!
    game.settle!

    expect(p1.graveyard.cards.map(&:name)).to include("Sol Ring")
    expect(p2.life).to eq(20 - 1)
  end
end
