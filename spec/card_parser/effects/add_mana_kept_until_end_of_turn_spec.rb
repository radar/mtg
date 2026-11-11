# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever ~ attacks, add {R}{R}{R}{G}{G}{G}. Until end of turn, you don't lose this mana as steps and phases end." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Ventmaw {4}{R}{G}\nCreature — Dragon\nFlying\n" \
      "Whenever this creature attacks, add {R}{R}{R}{G}{G}{G}. Until end of turn, you don't lose this mana as steps and phases end.\n4/4\n"
  end

  before { load_card(text) }

  let!(:ventmaw) { ResolvePermanent("Parsed Ventmaw", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds the mana when it attacks, and it lasts into the second main phase" do
    skip_to_combat!
    expect(p1.mana_pool.values.sum).to eq(0)
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: ventmaw, target: p2)
    current_turn.attackers_declared!
    game.settle!
    expect(p1.mana_pool[:red]).to eq(3)
    expect(p1.mana_pool[:green]).to eq(3)

    go_to_combat_damage!
    current_turn.end_of_combat!
    current_turn.second_main!
    expect(p1.mana_pool.values.sum).to eq(6)
  end

  it "leaves a plain mana ability alone" do
    expect(Magic::CardParser::Effects::AddManaKeptUntilEndOfTurn.parse("Add {G}.")).to be_nil
  end
end
