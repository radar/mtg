# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::PayEnergyXReanimate do
  include_context "two player game"

  let(:text) do
    "Parsed Hollow Dream {1}{B}\nEnchantment\n" \
      "Pay X {E}, Sacrifice a creature, Return ~ to its owner's hand: Return target creature card with mana value X from your graveyard to the battlefield. Activate only as a sorcery.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedHollowDream)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:dream) { ResolvePermanent("Parsed Hollow Dream", owner: p1) }
  let!(:fodder) { ResolvePermanent("Colossal Dreadmaw", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }

  before do
    p1.add_counter("energy", amount: 3)
    p1.graveyard.add(bears)
  end

  def reanimate(target, x:)
    p1.activate_ability(ability: dream.activated_abilities.first) do |a|
      a.targeting(target)
      a.pay_energy_x(x)
      a.pay_sacrifice(fodder)
      a.pay_self_return
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "pays X energy, sacrifices a creature, returns itself and reanimates a creature with mana value X" do
    reanimate(bears, x: 2)

    expect(p1.energy).to eq(1)
    expect(p1.creatures.map(&:name)).to eq(["Grizzly Bears"])
    expect(p1.graveyard.cards).to include(fodder.card)
    expect(p1.hand.cards).to include(dream.card)
  end

  it "does nothing when the target's mana value is not X" do
    reanimate(bears, x: 1)

    expect(p1.creatures).to be_empty
    expect(p1.graveyard.cards).to include(bears)
  end
end
