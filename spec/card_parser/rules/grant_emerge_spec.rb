# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Each creature spell you cast has emerge. The emerge cost is equal to its mana cost." do
  include_context "two player game"

  let(:text) do
    "Parsed Emerger {3}{R}\nCreature — Dragon\n" \
      "Each creature spell you cast has emerge. The emerge cost is equal to its mana cost.\n6/6\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEmerger)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:emerger) { ResolvePermanent("Parsed Emerger", owner: p1) }
  let(:spell) { Card("Colossal Dreadmaw", owner: p1) }

  before do
    game.tick!
    p1.hand.add(spell)
    p1.add_mana(green: 2)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets your creature spells emerge, sacrificing a creature to reduce the cost" do
    p1.cast(card: spell) do |action|
      action.emerge(emerger)
      action.pay_mana(green: 2)
    end

    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Emerger")
  end

  it "does not apply to an opponent's spells" do
    opponent_spell = Card("Colossal Dreadmaw", owner: p2)
    p2.hand.add(opponent_spell)

    expect { p2.cast(card: opponent_spell) { _1.emerge(emerger) } }.to raise_error(/does not have emerge/)
  end
end
