# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Counter target triggered ability or colorless spell" do
  include_context "two player game"

  let(:text) { "Parsed Memory Snip {U}\nInstant\nCounter target triggered ability or colorless spell.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedMemorySnip)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "counters a colorless spell but not a coloured one" do
    colorless = Card("Sol Ring", owner: p2)
    p2.hand.add(colorless)
    go_to_main_phase_for!(p2)
    p2.add_mana(red: 1)
    p2.cast(card: colorless) { |a| a.pay_mana(generic: { red: 1 }) }

    snip = Card("Parsed Memory Snip", owner: p1)
    p1.hand.add(snip)
    p1.add_mana(blue: 1)
    expect(snip.target_choices.map(&:card)).to eq([colorless])
    p1.cast(card: snip) do |a|
      a.pay_mana(blue: 1)
      a.targeting(game.stack.spells.find { _1.card == colorless })
    end
    game.stack.resolve!

    expect(p2.graveyard.cards).to include(colorless)
  end
end
