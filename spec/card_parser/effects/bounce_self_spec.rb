# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{2}{U}{U}: Return ~ to its owner's hand.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Bouncing Wizard {3}{U}{U}{U}\nLegendary Creature — Wizard\n{T}: Draw three cards.\n{2}{U}{U}: Return Parsed Bouncing Wizard to its owner's hand.\n3/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBouncingWizard)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:wizard) { ResolvePermanent("Parsed Bouncing Wizard", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "returns itself to its owner's hand, paying {2}{U}{U}" do
    p1.add_mana(blue: 4)
    p1.activate_ability(ability: wizard.activated_abilities.last) { _1.pay_mana(generic: { blue: 2 }, blue: 2) }
    game.stack.resolve!

    expect(wizard.zone).to be_nil
    expect(p1.hand.cards.map(&:name)).to include("Parsed Bouncing Wizard")
    expect(p1.permanents.map(&:name)).not_to include("Parsed Bouncing Wizard")
    expect(p1.mana_pool.values.sum).to eq(0)
  end
end
