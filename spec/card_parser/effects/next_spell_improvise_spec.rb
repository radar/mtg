# frozen_string_literal: true

require "spec_helper"

RSpec.describe "{U}, {T}: The next spell you cast this turn has improvise." do
  include_context "two player game"

  let(:text) do
    "Parsed Improviser\nLand\n{U}, {T}: The next spell you cast this turn has improvise.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedImproviser)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:land) { ResolvePermanent("Parsed Improviser", owner: p1) }
  let!(:artifact) { ResolvePermanent("Rakdos Signet", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets the next spell tap an artifact to pay for generic mana" do
    p1.add_mana(blue: 1)
    p1.activate_ability(ability: land.activated_abilities.first) { |a| a.pay_mana(blue: 1) }
    game.stack.resolve!
    game.settle!
    p1.hand.add(bears)
    p1.add_mana(green: 1)

    p1.cast(card: bears) do |action|
      action.improvise(artifact)
      action.pay_mana(green: 1)
    end
    game.stack.resolve!

    expect(artifact).to be_tapped
    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
  end
end
