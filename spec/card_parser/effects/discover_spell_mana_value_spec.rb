# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you cast a creature spell with power 5 or greater, discover X, where X is that spell's mana value." do
  include_context "two player game"

  let(:text) do
    "Parsed Vortex {3}{G}\nEnchantment\n" \
      "Whenever you cast a creature spell with power 5 or greater, discover X, where X is that spell's mana value.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedVortex)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:vortex) { ResolvePermanent("Parsed Vortex", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "discovers on a big creature spell" do
    expect(Magic::Choice::Discover).to receive(:perform).with(actor: vortex, value: 6)
    card = Card("Shivan Dragon", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 6)
    p1.cast(card:) { |a| a.pay_mana(red: 2, generic: { red: 4 }) }
    game.settle!
  end

  it "ignores a small creature spell" do
    expect(Magic::Choice::Discover).not_to receive(:perform)
    card = Card("Grizzly Bears", owner: p1)
    p1.hand.add(card)
    p1.add_mana(green: 2)
    p1.cast(card:) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }
    game.settle!
  end
end
