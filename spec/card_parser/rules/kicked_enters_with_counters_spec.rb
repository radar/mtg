# frozen_string_literal: true

require "spec_helper"

RSpec.describe "If ~ was kicked, it enters with counters and with haste" do
  include_context "two player game"

  let(:text) do
    "Parsed Kicked Pouncer {1}{R}\nCreature — Eldrazi\nKicker {2}{C}\nIf ~ was kicked, it enters with two +1/+1 counters and a trample counter on it and with haste.\n3/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedKickedPouncer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:card) { Card("Parsed Kicked Pouncer", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "enters with counters and haste when kicked" do
    p1.hand.add(card)
    p1.add_mana(red: 1, colorless: 4)
    p1.cast(card: card) do |a|
      a.pay_mana(generic: { colorless: 1 }, red: 1)
      a.pay_kicker(generic: { colorless: 2 }, colorless: 1)
    end
    game.stack.resolve!
    game.settle!
    pouncer = p1.creatures.find { _1.name == "Parsed Kicked Pouncer" }

    expect(pouncer.power).to eq(5)
    expect(pouncer.counters.of_type(Magic::Counters::Trample).count).to eq(1)
    expect(pouncer.has_keyword?(Magic::Cards::Keywords::HASTE)).to eq(true)
  end

  it "enters as a plain creature when not kicked" do
    pouncer = ResolvePermanent("Parsed Kicked Pouncer")

    expect(pouncer.power).to eq(3)
    expect(pouncer.counters.of_type(Magic::Counters::Trample).count).to eq(0)
    expect(pouncer.has_keyword?(Magic::Cards::Keywords::HASTE)).to eq(false)
  end
end
