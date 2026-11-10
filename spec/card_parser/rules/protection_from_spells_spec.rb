# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Protection from spells and from permanents that were cast this turn" do
  include_context "two player game"

  let(:text) do
    "Parsed Warded Eldrazi {3}\nCreature — Eldrazi\nFlying, protection from spells and from permanents that were cast this turn\n4/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedWardedEldrazi)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "has two protections" do
    eldrazi = ResolvePermanent("Parsed Warded Eldrazi")
    expect(eldrazi.protections.size).to eq(2)
    expect(eldrazi.protections.count(&:from_spells?)).to eq(1)
  end
end
