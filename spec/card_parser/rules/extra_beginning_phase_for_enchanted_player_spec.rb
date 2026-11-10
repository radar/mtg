# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::ExtraBeginningPhaseForEnchantedPlayer do
  include_context "two player game"

  let(:text) do
    "Parsed Second Dusk {4}{U}{U}\nEnchantment — Aura\nEnchant player\n" \
      "At the beginning of each of enchanted player's postcombat main phases, there is an additional beginning phase after this phase.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSecondDusk)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def enchant(player)
    cast_and_resolve(card: Card("Parsed Second Dusk", owner: p1), player: p1, targeting: player)
  end

  def to_second_main!
    current_turn.beginning_of_combat!
    current_turn.declare_attackers!
    current_turn.end_of_combat!
    current_turn.second_main!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds an untap, upkeep and draw step after the enchanted player's postcombat main phase" do
    enchant(p1)
    to_second_main!

    %w[untap upkeep draw end].each do |step|
      current_turn.advance_step!
      expect(current_turn.step).to eq(step)
    end
  end

  it "does nothing for a different player's postcombat main phase" do
    enchant(p2)
    to_second_main!
    current_turn.advance_step!
    expect(current_turn.step).to eq("end")
  end
end
