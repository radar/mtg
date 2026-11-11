# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "{1}{R}: You may put a creature card with total power and toughness 5 or less from your hand onto the battlefield. That creature gains haste. At the beginning of the next end step, sacrifice that creature." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Meek Strike {R}
      Enchantment
      {1}{R}: You may put a creature card with total power and toughness 5 or less from your hand onto the battlefield. That creature gains haste. At the beginning of the next end step, sacrifice that creature.
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:enchantment) { ResolvePermanent("Parsed Meek Strike", owner: p1) }
  let!(:small) { Card("Grizzly Bears", owner: p1) }
  let!(:big) { Card("Serra Angel", owner: p1) }

  def activate
    p1.hand.add(small)
    p1.hand.add(big)
    p1.add_mana(red: 2)
    p1.activate_ability(ability: enchantment.activated_abilities.first) { |a| a.pay_mana(generic: { red: 1 }, red: 1) }
    game.stack.resolve!
  end

  it "only offers creature cards with total power and toughness 5 or less" do
    activate

    expect(game.choices.first.choices).to eq([small])
  end

  it "puts the creature onto the battlefield with haste" do
    activate
    game.resolve_choice!(targets: [small])
    permanent = p1.creatures.find { _1.name == "Grizzly Bears" }

    expect(permanent).to have_keyword(:haste)
  end

  it "sacrifices the creature at the beginning of the next end step" do
    activate
    game.resolve_choice!(targets: [small])
    current_turn.end!
    game.settle!
    game.stack.resolve! until game.stack.empty?

    expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "may be declined" do
    activate
    game.skip_choice!

    expect(p1.creatures).to be_empty
  end
end
