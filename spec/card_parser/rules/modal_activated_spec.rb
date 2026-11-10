# frozen_string_literal: true

require "spec_helper"

RSpec.describe "{2}, Sacrifice two artifacts: Choose one —" do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Shaper {W}{U}{B}{R}
      Artifact Creature — Human
      {2}, Sacrifice two artifacts: Choose one —
      • ~ deals 3 damage to target player or planeswalker.
      • Target creature gets -4/-4 until end of turn.
      • You gain 5 life.
      4/4
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedShaper)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:shaper) { ResolvePermanent("Parsed Shaper", owner: p1) }
  let!(:ring) { ResolvePermanent("Sol Ring", owner: p1) }
  let!(:ring2) { ResolvePermanent("Sol Ring", owner: p1) }

  def activate(index, sacrifice: [ring, ring2], target: nil)
    p1.add_mana(red: 2)
    p1.activate_ability(ability: shaper.activated_abilities[index]) do |action|
      action.targeting(target) if target
      action.pay_mana(generic: { red: 2 })
      sacrifice.each { action.pay_sacrifice(_1) }
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "has one activated ability per mode" do
    expect(shaper.activated_abilities.size).to eq(3)
  end

  it "deals 3 damage to target player" do
    activate(0, target: p2)

    expect(p2.life).to eq(17)
    expect(p1.artifacts).not_to include(ring, ring2)
  end

  it "gives target creature -4/-4" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    activate(1, target: bears)

    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "gains 5 life" do
    activate(2)

    expect(p1.life).to eq(25)
  end
end
