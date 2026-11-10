# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Enters with a number of counters equal to the greatest mana value among cards in exile" do
  include_context "two player game"

  let(:text) do
    "Parsed Exile Brute {4}\nCreature — Eldrazi\n~ enters with a number of +1/+1 counters on it equal to the greatest mana value among cards in exile.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedExileBrute)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "enters with counters equal to the greatest mana value in exile" do
    Card("Serra Angel", owner: p2).exile!
    Card("Grizzly Bears", owner: p1).exile!
    brute = ResolvePermanent("Parsed Exile Brute")

    expect(brute.power).to eq(2 + 5)
  end

  it "enters without counters when exile is empty" do
    brute = ResolvePermanent("Parsed Exile Brute")

    expect(brute.power).to eq(2)
  end
end
