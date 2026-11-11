# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever a player taps a basic land for mana, that player adds one mana of any type that land produced." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Leaping Elemental {3}{R}
      Creature — Elemental
      Whenever a player taps a basic land for mana, that player adds one mana of any type that land produced.
      4/4
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
    ResolvePermanent("Parsed Leaping Elemental", owner: p1)
  end

  it "adds another mana of the same type when you tap a basic land" do
    forest = ResolvePermanent("Forest", owner: p1)
    p1.activate_ability(ability: forest.activated_abilities.first) { _1.choose(:green) }

    expect(p1.mana_pool[:green]).to eq(2)
  end

  it "does the same for an opponent's basic land" do
    go_to_main_phase_for!(p2)
    island = ResolvePermanent("Island", owner: p2)
    p2.activate_ability(ability: island.activated_abilities.first) { _1.choose(:blue) }

    expect(p2.mana_pool[:blue]).to eq(2)
  end

  it "does not add mana for a nonbasic land" do
    land = ResolvePermanent("Botanical Plaza", owner: p1)
    land.untap!
    ability = land.activated_abilities.first
    p1.activate_ability(ability:) { _1.choose(ability.choices.first) }

    expect(p1.mana_pool.values.sum).to eq(1)
  end
end
