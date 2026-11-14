# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

# "{X}{X}, {T}, Sacrifice ~: Create X Treasure tokens.": X in an activated ability's effects is the X paid for it.
RSpec.describe "CardParser generated activated abilities with {X} in the cost" do
  include CardParserHelpers
  include_context "two player game"

  def soldiers = p1.creatures.select { _1.name == "Soldier" }

  it "creates X Treasure tokens (Treasure Vault)" do
    load_card("Parsed Treasure Vault X {2}\nArtifact\n{X}{X}, {T}, Sacrifice ~: Create X Treasure tokens.\n")
    vault = ResolvePermanent("Parsed Treasure Vault X", owner: p1)
    p1.add_mana(red: 4)
    p1.activate_ability(ability: vault.activated_abilities.first, value_for_x: 2) { |a| a.pay_mana(x: { red: 4 }) }
    game.stack.resolve!
    game.settle!

    expect(p1.permanents.count { _1.name == "Treasure" }).to eq(2)
    expect(p1.permanents).not_to include(vault)
  end

  it "creates X creature tokens, and none for X = 0" do
    load_card("Parsed X Soldier Maker {3}{W}\nCreature — Human Soldier\n{X}, {T}: Create X 1/1 white Soldier creature tokens.\n2/2\n")
    captain = ResolvePermanent("Parsed X Soldier Maker", owner: p1)
    p1.add_mana(white: 3)
    p1.activate_ability(ability: captain.activated_abilities.first, value_for_x: 3) { |a| a.pay_mana(x: { white: 3 }) }
    game.stack.resolve!
    game.settle!
    expect(soldiers.size).to eq(3)

    captain.untap!
    p1.activate_ability(ability: captain.activated_abilities.first)
    game.stack.resolve!
    game.settle!
    expect(soldiers.size).to eq(3)
  end

  it "leaves X inside a later choice unsupported" do
    expect { Magic::CardParser.parse("Parsed Seer {2}\nArtifact\n{X}, {T}: Scry 1. Create X Treasure tokens.\n") }
      .to raise_error(Magic::CardParser::UnsupportedCard)
  end
end
