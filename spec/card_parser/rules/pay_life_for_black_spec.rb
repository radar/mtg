# frozen_string_literal: true

require "spec_helper"

RSpec.describe "For each {B} in a cost, you may pay 2 life rather than pay that mana." do
  include_context "two player game"

  let(:text) do
    "Parsed Lifepayer {2}{B}\nCreature — Vampire\n" \
      "For each {B} in a cost, you may pay 2 life rather than pay that mana.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLifepayer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:lifepayer) { ResolvePermanent("Parsed Lifepayer", owner: p1) }

  before { game.tick! }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets you pay 2 life in place of {B} when casting" do
    p1.add_mana(black: 1)
    p1.cast(card: Card("Doom Blade", owner: p1)) do |a|
      a.pay_life_for_black(1)
      a.pay_mana(generic: { black: 1 })
      a.targeting(ResolvePermanent("Grizzly Bears", owner: p2))
    end

    expect(p1.life).to eq(18)
  end
end
