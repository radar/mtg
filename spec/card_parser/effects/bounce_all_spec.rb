# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Mass bounce effects" do
  include_context "two player game"
  include CardParserHelpers

  describe "Return all attacking creatures to their owner's hand. (Aetherize)" do
    let(:text) { "Parsed Aetherize {3}{U}\nInstant\nReturn all attacking creatures to their owner's hand.\n" }
    let!(:card_class) { load_card(text) }
    let!(:attacker) { ResolvePermanent("Grizzly Bears", owner: p1) }
    let!(:stay_home) { ResolvePermanent("Vampire Nighthawk", owner: p1) }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "returns only the attacking creatures" do
      skip_to_combat!
      current_turn.declare_attackers!
      p1.declare_attacker(attacker:, target: p2)

      card = Card("Parsed Aetherize", owner: p2)
      p2.hand.add(card)
      p2.add_mana(blue: 4)
      p2.cast(card:) { _1.pay_mana(blue: 1, generic: { blue: 3 }) }
      game.stack.resolve!
      game.settle!

      expect(p1.hand.cards.map(&:name)).to include("Grizzly Bears")
      expect(p1.permanents.map(&:name)).to eq(["Vampire Nighthawk"])
    end
  end

  describe "Return all nonland permanents target player controls to their owner's hand. (River's Rebuke)" do
    let(:text) do
      "Parsed Rivers Rebuke {4}{U}{U}\nSorcery\nReturn all nonland permanents target player controls to their owner's hand.\n"
    end
    let!(:card_class) { load_card(text) }
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
    let!(:island) { ResolvePermanent("Island", owner: p2) }
    let!(:own) { ResolvePermanent("Vampire Nighthawk", owner: p1) }

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "returns the target player's nonland permanents only" do
      go_to_main_phase!
      card = Card("Parsed Rivers Rebuke", owner: p1)
      p1.hand.add(card)
      p1.add_mana(blue: 6)
      p1.cast(card:) do |action|
        action.pay_mana(blue: 2, generic: { blue: 4 })
        action.targeting(p2)
      end
      game.stack.resolve!
      game.settle!

      expect(p2.hand.cards.map(&:name)).to include("Grizzly Bears")
      expect(p2.permanents.map(&:name)).to eq(["Island"])
      expect(p1.permanents.map(&:name)).to eq(["Vampire Nighthawk"])
    end
  end
end
