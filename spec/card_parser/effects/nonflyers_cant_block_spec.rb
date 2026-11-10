# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Creatures without flying can't block this turn." do
  include_context "two player game"

  let(:text) { "Parsed Rout Wave {2}{R}\nSorcery\nCreatures without flying can't block this turn.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedRoutWave)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:attacker) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let(:card) { Card("Parsed Rout Wave", owner: p1) }

  def cast_wave
    p1.hand.add(card)
    p1.add_mana(red: 3)
    p1.cast(card:) { |action| action.pay_mana(generic: { red: 2 }, red: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "stops creatures without flying from blocking, including ones that enter later" do
    cast_wave
    late_bears = ResolvePermanent("Grizzly Bears", owner: p2)

    expect(late_bears.can_block?(attacker)).to be(false)
  end

  it "lets creatures with flying block" do
    cast_wave
    flyer = ResolvePermanent("Mistral Singer", owner: p2)

    expect(flyer.can_block?(attacker)).to be(true)
  end

  it "does not apply before the spell resolves" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)

    expect(bears.can_block?(attacker)).to be(true)
  end
end
