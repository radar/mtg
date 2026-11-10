# frozen_string_literal: true

require "spec_helper"

RSpec.describe "you become the monarch" do
  include_context "two player game"

  let(:text) { "Parsed Monarch Knight {2}{W}\nCreature — Human Knight\nWhen ~ enters, you become the monarch.\n2/2\n" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes the controller the monarch when it enters" do
    unless Magic::Cards.const_defined?(:ParsedMonarchKnight)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    ResolvePermanent("Parsed Monarch Knight", owner: p1)
    game.settle!

    expect(p1).to be_monarch
  end
end
