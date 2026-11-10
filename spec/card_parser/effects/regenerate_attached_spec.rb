# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::RegenerateAttached do
  include_context "two player game"

  let(:text) do
    "Parsed Mantle {1}{B}\nEnchantment — Aura\nEnchant creature\n{B}: Regenerate enchanted creature.\n"
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "parses only enchanted or equipped creature" do
    expect(described_class.parse("Regenerate enchanted creature.")).not_to be_nil
    expect(described_class.parse("Regenerate ~.")).to be_nil
  end

  it "gives the enchanted creature a regeneration shield" do
    TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text))) unless Magic::Cards.const_defined?(:ParsedMantle)
    go_to_main_phase!
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    p1.add_mana(black: 2)
    aura = p1.cast(card: Card("Parsed Mantle", owner: p1)) { |a| a.pay_mana(generic: { black: 1 }, black: 1); a.targeting(bears) }
    game.stack.resolve!
    game.settle!
    mantle = bears.attachments.first
    p1.add_mana(black: 1)
    p1.activate_ability(ability: mantle.activated_abilities.first) { |a| a.pay_mana(black: 1) }
    game.stack.resolve!
    game.settle!

    expect(bears.regeneration_shield?).to be(true)
  end
end
