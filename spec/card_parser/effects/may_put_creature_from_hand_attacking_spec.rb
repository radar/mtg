# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever ~ attacks an opponent, you may put an Angel, Demon, or Dragon creature card from your hand onto the battlefield tapped and attacking that opponent." do
  include_context "two player game"

  let(:text) do
    "Parsed Hellkite Caller {1}{R}\nCreature — Human Cleric\n" \
      "Whenever ~ attacks an opponent, you may put an Angel, Demon, or Dragon creature card from your hand onto the battlefield tapped and attacking that opponent.\n" \
      "2/2\n"
  end

  let(:dragon_text) { "Parsed Test Dragon {R}\nCreature — Dragon\n1/1\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedHellkiteCaller)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    unless Magic::Cards.const_defined?(:ParsedTestDragon)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(dragon_text)))
    end
    go_to_main_phase!
  end

  let!(:caller) { ResolvePermanent("Parsed Hellkite Caller", owner: p1) }
  let(:dragon) { Card("Parsed Test Dragon", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }

  def attack!
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: caller, target: p2)
    current_turn.attackers_declared!
    game.settle!
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a Dragon from hand onto the battlefield tapped and attacking that opponent" do
    p1.hand.add(dragon)
    attack!
    game.resolve_choice!(targets: [dragon])

    permanent = p1.creatures.find { _1.name == "Parsed Test Dragon" }
    expect(permanent).to be_tapped
    expect(current_turn.combat.attacking?(permanent)).to be(true)
    expect(current_turn.combat.attack_for_attacker(permanent).target).to eq(p2)
  end

  it "does not offer a creature of another type" do
    p1.hand.add(bears)
    attack!

    expect(game.choices).to be_empty
  end

  it "lets the player decline" do
    p1.hand.add(dragon)
    attack!
    game.skip_choice!

    expect(p1.hand.cards).to include(dragon)
  end
end
