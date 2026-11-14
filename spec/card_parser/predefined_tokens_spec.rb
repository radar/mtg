# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

# Real cards' text (renamed "Parsed ...") creating the engine's predefined tokens (Magic::Tokens).
RSpec.describe "CardParser predefined tokens in play" do
  include CardParserHelpers
  include_context "two player game"

  def tokens(name) = p1.permanents.by_name(name)

  def cast_spell(name, **mana)
    go_to_main_phase!
    spell = Card(name, owner: p1)
    p1.hand.add(spell)
    p1.add_mana(**mana)
    p1.cast(card: spell) { _1.auto_pay_mana }
    game.stack.resolve!
    game.settle!
  end

  context "Powerstone" do
    it "Koilos Roc: creates a tapped Powerstone when it enters" do
      load_card("Parsed Roc {4}{U}\nCreature — Bird\nFlash\nFlying\n" \
                "When this creature enters, create a tapped Powerstone token.\n3/3\n")
      ResolvePermanent("Parsed Roc", owner: p1)

      expect(tokens("Powerstone").size).to eq(1)
      powerstone = tokens("Powerstone").first
      expect(powerstone).to be_tapped
      expect(powerstone.activated_abilities.map(&:class)).to eq([Magic::Tokens::Powerstone::ManaAbility])
    end

    it "a spell that creates two tapped Powerstones (Splitting the Powerstone's line)" do
      load_card("Parsed Split {2}{U}\nInstant\nCreate two tapped Powerstone tokens.\n")
      cast_spell("Parsed Split", blue: 3)

      expect(tokens("Powerstone").size).to eq(2)
      expect(tokens("Powerstone")).to all(be_tapped)
    end
  end
end
