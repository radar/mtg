# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Whenever you cast a colorless spell, copy it. You may choose new targets for the copy.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Echo Engine {2}\nEnchantment\n" \
      "Whenever you cast a colorless spell, copy it. You may choose new targets for the copy.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEchoEngine)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes a token copy of a colorless permanent spell" do
    ResolvePermanent("Parsed Echo Engine", owner: p1)
    ring = Card("Sol Ring", owner: p1).tap { p1.hand.add(_1) }

    p1.add_mana(colorless: 1)
    p1.cast(card: ring) { |a| a.pay_mana(generic: { colorless: 1 }) }
    game.settle!
    game.stack.resolve!
    game.settle!

    expect(p1.permanents.count { _1.name == "Sol Ring" }).to eq(2)
  end
end
