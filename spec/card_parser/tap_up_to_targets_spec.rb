# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Tap up to two target creatures" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedFrostbinder)
      text = "Parsed Frostbinder {2}{U}\nCreature — Wizard\nWhen ~ enters, tap up to two target creatures.\n2/2\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "taps each chosen target" do
    first = ResolvePermanent("Grizzly Bears", owner: p2)
    second = ResolvePermanent("Grizzly Bears", owner: p2)
    third = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Parsed Frostbinder", owner: p1)
    game.settle!
    game.resolve_choice!(targets: [first, second])
    game.settle!

    expect([first, second, third].map(&:tapped?)).to eq([true, true, false])
  end
end
